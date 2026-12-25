-- For every rule and every threshold: how many alerts does it raise, how many are worth an investigator's time,
-- and how much better is it than picking account-days at random?
with base as (
    select period, count(*) as account_days, count(*) filter (is_suspicious) as suspicious_days
    from {{ ref('fct_account_day') }}
    where period <> 'history'
    group by period
)

select
    f.period,
    l.rule_id,
    l.rule_name,
    l.level,
    l.threshold,
    l.is_starting_value,
    count(*)                                                                  as alerts,
    count(*) filter (f.is_suspicious)                                         as true_alerts,
    count(*) filter (not f.is_suspicious)                                     as false_alerts,
    true_alerts / alerts                                                      as precision_rate,
    true_alerts / b.suspicious_days                                           as capture_rate,
    precision_rate / (b.suspicious_days / b.account_days)                     as times_better_than_random
from {{ ref('fct_rule_level') }} as f
join {{ ref('rule_levels') }}    as l on l.rule_id = f.rule_id and f.level >= l.level
join base                        as b on b.period = f.period
group by f.period, l.rule_id, l.rule_name, l.level, l.threshold, l.is_starting_value, b.suspicious_days, b.account_days
