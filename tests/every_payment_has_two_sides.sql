-- No payment may be lost or doubled on the way from the raw file to the fact table.
select *
from (select count(*) as movements, sum(amount) filter (direction = 'out') as paid from {{ ref('fct_movements') }})
cross join (select count(*) as payments, sum(amount_paid) as paid_raw from {{ ref('stg_transactions') }})
where movements <> 2 * payments or paid <> paid_raw
