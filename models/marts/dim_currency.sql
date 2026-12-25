-- What is one unit of each currency worth in US dollars? The rates are read from the currency conversions in the data itself.
with quotes as (
    select payment_currency as currency, amount_received / amount_paid as usd_per_unit
    from {{ ref('stg_transactions') }}
    where receiving_currency = 'US Dollar' and payment_currency <> 'US Dollar' and amount_received >= 10

    union all

    select receiving_currency, amount_paid / amount_received
    from {{ ref('stg_transactions') }}
    where payment_currency = 'US Dollar' and receiving_currency <> 'US Dollar' and amount_paid >= 10
)

select currency, median(usd_per_unit) as usd_per_unit, count(*) as quotes
from quotes
group by currency

union all

select 'US Dollar', 1.0, null
