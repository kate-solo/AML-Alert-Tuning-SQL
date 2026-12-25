-- What would we lose by switching a rule off? Counts the alerts that only this rule raises, and how many of them are real.
select
    a.period,
    a.rule_book,
    l.rule_id,
    l.rule_name,
    l.threshold,
    count(*) filter (a.reasons like '%' || c.rule_id || '%')                                        as alerts,
    count(*) filter (a.reasons = c.rule_id)                                                         as alerts_only_this_rule,
    count(*) filter (a.reasons = c.rule_id and a.is_suspicious)                                     as finds_only_this_rule
from {{ ref('fct_alert') }}     as a
join {{ ref('chosen_levels') }} as c on c.rule_book = a.rule_book
join {{ ref('rule_levels') }}   as l on l.rule_id = c.rule_id and l.level = c.level
group by a.period, a.rule_book, l.rule_id, l.rule_name, l.threshold
