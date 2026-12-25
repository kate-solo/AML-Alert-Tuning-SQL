-- Payments that belong to a named laundering scheme, so we can ask "was this scheme noticed at all?".
select
    attempt_id,
    pattern,
    ts::date                          as paid_on,
    from_bank || '-' || from_account  as from_account_key,
    to_bank || '-' || to_account      as to_account_key
from read_parquet('{{ var("attempts_path") }}')
where ts::date <= date '{{ var("last_day") }}'
