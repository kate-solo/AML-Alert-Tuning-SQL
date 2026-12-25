-- One row per bank account, with a small integer key so the large joins stay fast.
with accounts as (
    select from_account_key as account_key from {{ ref('stg_transactions') }}
    union
    select to_account_key from {{ ref('stg_transactions') }}
)

select
    row_number() over (order by account_key)::int as account_id,
    account_key,
    split_part(account_key, '-', 1)               as bank_id
from accounts
