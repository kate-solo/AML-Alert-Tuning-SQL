-- How strictly does each account-day break each rule? Level 0 means the rule stays silent; a higher level means
-- the account-day would still alert under a stricter threshold.
with measures as (
    unpivot (
        select account_id, paid_on, period, is_suspicious,
               near_limit_payments_3d::double as near_limit_payments_3d, passed_through_usd_2d::double as passed_through_usd_2d,
               recipients_3d::double as recipients_3d, senders_3d::double as senders_3d,
               round_payments_3d::double as round_payments_3d, new_counterparties::double as new_counterparties,
               currencies_3d::double as currencies_3d
        from {{ ref('fct_account_day') }}
        where period <> 'history'
    )
    on near_limit_payments_3d, passed_through_usd_2d, recipients_3d, senders_3d,
       round_payments_3d, new_counterparties, currencies_3d
    into name measure value reading
)

select
    m.account_id,
    m.paid_on,
    m.period,
    m.is_suspicious,
    l.rule_id,
    max(l.level) as level
from measures as m
join {{ ref('rule_levels') }} as l on l.measure = m.measure and m.reading >= l.threshold
group by all
