-- The work list: one row per account and day that at least one rule flags, for each rule book.
select
    c.rule_book,
    f.account_id,
    f.paid_on,
    f.period,
    f.is_suspicious,
    count(*)                                         as rules_broken,
    string_agg(f.rule_id, ', ' order by f.rule_id)   as reasons
from {{ ref('fct_rule_level') }} as f
join {{ ref('chosen_levels') }}  as c on c.rule_id = f.rule_id and f.level >= c.level
group by c.rule_book, f.account_id, f.paid_on, f.period, f.is_suspicious
