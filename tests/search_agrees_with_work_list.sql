-- The threshold search counts alerts in a compressed way; the work list counts them one by one. Both must agree.
select s.alerts, c.alerts as listed, s.true_alerts, c.true_alerts as listed_true
from {{ ref('threshold_search') }} as s
join {{ ref('rule_book_comparison') }} as c on c.period = 'tune' and c.rule_book = 'tuned'
where s.choice_rank = 1 and (s.alerts <> c.alerts or s.true_alerts <> c.true_alerts)
