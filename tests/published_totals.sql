{{ config(tags=['full_data']) }}
-- The file must match the totals IBM publishes for HI-Small: 5M transactions, 515K accounts, 5.1K laundering transactions.
with raw as (select * from read_parquet('{{ var("transactions_path") }}')),
totals as (
    select
        (select count(*) from raw)                         as transactions,
        (select count(*) from raw where is_laundering = 1) as laundering,
        (select count(*) from (select from_bank, from_account from raw union select to_bank, to_account from raw)) as accounts
)
select * from totals
where transactions // 100000 <> 50 or accounts // 1000 <> 515 or laundering // 100 <> 51
