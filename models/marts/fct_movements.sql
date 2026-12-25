-- Every payment seen from both sides: once as money out for the sender, once as money in for the receiver.
with payments as (
    select
        t.*,
        sender.account_id                       as sender_id,
        receiver.account_id                     as receiver_id,
        t.amount_paid * paid.usd_per_unit       as amount_usd,
        sender.account_id = receiver.account_id as is_own_transfer
    from {{ ref('stg_transactions') }} as t
    join {{ ref('dim_account') }}  as sender   on sender.account_key = t.from_account_key
    join {{ ref('dim_account') }}  as receiver on receiver.account_key = t.to_account_key
    join {{ ref('dim_currency') }} as paid     on paid.currency = t.payment_currency
)

select transaction_id, paid_on, 'out' as direction, sender_id as account_id, receiver_id as counterparty_id,
       amount_paid as amount, payment_currency as currency, amount_usd, payment_format, is_own_transfer, is_laundering
from payments

union all

select transaction_id, paid_on, 'in', receiver_id, sender_id,
       amount_received, receiving_currency, amount_usd, payment_format, is_own_transfer, is_laundering
from payments
