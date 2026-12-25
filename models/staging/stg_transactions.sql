-- One clean row per payment inside the simulated period, with a single key per bank account.
select
    row_number() over (order by ts, from_bank, from_account, to_bank, to_account, amount_paid, payment_format) as transaction_id,
    ts                                as paid_at,
    ts::date                          as paid_on,
    from_bank || '-' || from_account  as from_account_key,
    to_bank || '-' || to_account      as to_account_key,
    amount_paid,
    payment_currency,
    amount_received,
    receiving_currency,
    payment_format,
    is_laundering = 1                 as is_laundering
from read_parquet('{{ var("transactions_path") }}')
where ts::date <= date '{{ var("last_day") }}'
