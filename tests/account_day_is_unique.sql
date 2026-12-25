-- The alert unit is one account on one day, so that pair must be unique.
select account_id, paid_on from {{ ref('fct_account_day') }} group by all having count(*) > 1
