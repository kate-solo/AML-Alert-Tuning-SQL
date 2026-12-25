-- The two rule books side by side: the starting thresholds and the ones the tuning days selected.
select 'starting' as rule_book, rule_id, level from {{ ref('rule_levels') }} where is_starting_value

union all

select 'tuned', upper(replace(name, 'c', 'r')), level
from (
    unpivot (select c1, c2, c3, c4, c5, c6, c7 from {{ ref('threshold_search') }} where choice_rank = 1)
    on c1, c2, c3, c4, c5, c6, c7 into name name value level
)
where level < 9
