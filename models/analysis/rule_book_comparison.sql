-- How many alerts would investigators have to open under each rule book, and how much suspicious activity would they find?
with base as (
    select period, count(*) as account_days, count(*) filter (is_suspicious) as suspicious_days
    from {{ ref('fct_account_day') }}
    where period <> 'history'
    group by period
),

books as (
    select
        a.period,
        a.rule_book,
        b.account_days,
        b.suspicious_days,
        count(*)                                     as alerts,
        count(*) filter (a.is_suspicious)            as true_alerts
    from {{ ref('fct_alert') }} as a
    join base as b on b.period = a.period
    group by a.period, a.rule_book, b.account_days, b.suspicious_days
)

select
    *,
    alerts - true_alerts                                                               as false_alerts,
    true_alerts / alerts                                                               as precision_rate,
    true_alerts / suspicious_days                                                      as capture_rate,
    alerts / true_alerts                                                               as alerts_per_find,
    1 - alerts / first_value(alerts) over (partition by period order by rule_book)     as alert_reduction
from books
