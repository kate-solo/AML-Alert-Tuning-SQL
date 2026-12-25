-- Which combination of thresholds raises the fewest alerts while still catching what the starting rules catch?
-- Tuning days only. An alert is one account on one day, however many rules it breaks.
with patterns as (
    -- Account-days that break the rules in exactly the same way are counted together: about a million rows become a few hundred.
    select r1, r2, r3, r4, r5, r6, r7, count(*) as account_days, count(*) filter (is_suspicious) as suspicious_days
    from (
        select
            account_id, paid_on, is_suspicious,
            coalesce(max(level) filter (rule_id = 'R1'), 0) as r1,
            coalesce(max(level) filter (rule_id = 'R2'), 0) as r2,
            coalesce(max(level) filter (rule_id = 'R3'), 0) as r3,
            coalesce(max(level) filter (rule_id = 'R4'), 0) as r4,
            coalesce(max(level) filter (rule_id = 'R5'), 0) as r5,
            coalesce(max(level) filter (rule_id = 'R6'), 0) as r6,
            coalesce(max(level) filter (rule_id = 'R7'), 0) as r7
        from {{ ref('fct_rule_level') }}
        where period = 'tune'
        group by account_id, paid_on, is_suspicious
    )
    group by all
),

options as (
    select rule_id, level from {{ ref('rule_levels') }}
    union all
    select distinct rule_id, 9 from {{ ref('rule_levels') }}   -- 9 = rule switched off
),

combinations as (
    select a.level as c1, b.level as c2, c.level as c3, d.level as c4, e.level as c5, f.level as c6, g.level as c7
    from options as a, options as b, options as c, options as d, options as e, options as f, options as g
    where a.rule_id = 'R1' and b.rule_id = 'R2' and c.rule_id = 'R3' and d.rule_id = 'R4'
      and e.rule_id = 'R5' and f.rule_id = 'R6' and g.rule_id = 'R7'
),

scored as (
    select c1, c2, c3, c4, c5, c6, c7,
           sum(account_days)::bigint    as alerts,
           sum(suspicious_days)::bigint as true_alerts
    from combinations
    join patterns
      on r1 >= c1 or r2 >= c2 or r3 >= c3 or r4 >= c4 or r5 >= c5 or r6 >= c6 or r7 >= c7
    group by all
),

starting as (
    select s.alerts, s.true_alerts
    from scored as s
    where (c1, c2, c3, c4, c5, c6, c7) = (
        select (max(level) filter (rule_id = 'R1'), max(level) filter (rule_id = 'R2'), max(level) filter (rule_id = 'R3'),
                max(level) filter (rule_id = 'R4'), max(level) filter (rule_id = 'R5'), max(level) filter (rule_id = 'R6'),
                max(level) filter (rule_id = 'R7'))
        from {{ ref('rule_levels') }}
        where is_starting_value
    )
)

select
    s.*,
    s.true_alerts >= starting.true_alerts * {{ var('capture_margin') }} as catches_enough,
    row_number() over (
        order by catches_enough desc, s.alerts, s.true_alerts desc, c1, c2, c3, c4, c5, c6, c7
    )                                                                   as choice_rank
from scored as s
cross join starting
qualify choice_rank <= 1000
