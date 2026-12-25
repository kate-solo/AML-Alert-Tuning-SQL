"""Cut a small, reproducible sample of the real files so the pipeline can run in CI without the 476 MB download."""
import pathlib

import duckdb

DATA = pathlib.Path(__file__).resolve().parents[1] / "data"
con = duckdb.connect()
con.execute("set memory_limit='1500MB'")
con.execute(f"""
copy (
    with t as (select * from read_parquet('{DATA}/transactions.parquet')),
    a as (select * from read_parquet('{DATA}/laundering_attempts.parquet') where attempt_id <= 60),
    people as (select from_account as account from a union select to_account from a),
    quotes as (   -- keeps every currency convertible to US dollars
        select * from t
        where payment_currency <> receiving_currency and 'US Dollar' in (payment_currency, receiving_currency)
          and greatest(amount_paid, amount_received) >= 1000
        qualify row_number() over (partition by payment_currency, receiving_currency order by ts, from_account, to_account, amount_paid) <= 40
    )
    select * from t where from_account in (from people) and to_account in (from people)
    union
    select * from t where hash(from_account) % 1000 < 4 and from_account <> to_account
    union
    select * from quotes
    order by all
) to '{DATA}/sample/transactions.parquet' (compression zstd)""")
con.execute(f"copy (from read_parquet('{DATA}/laundering_attempts.parquet') where attempt_id <= 60) "
            f"to '{DATA}/sample/laundering_attempts.parquet' (compression zstd)")
print(con.sql(f"select count(*), sum(is_laundering) from read_parquet('{DATA}/sample/transactions.parquet')").fetchall())
