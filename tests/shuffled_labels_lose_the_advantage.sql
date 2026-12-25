{{ config(tags=['full_data']) }}
-- With random labels the rules must be no better than chance (1.0, give or take 5%).
select rule_book, avg(times_better_than_random) as advantage
from {{ ref('shuffled_label_control') }}
group by rule_book
having avg(times_better_than_random) not between 0.95 and 1.05
