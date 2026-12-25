-- Seen as whole laundering schemes instead of single days: how many schemes had at least one participant flagged?
with involved as (
    select s.attempt_id, s.pattern, a.account_id, s.paid_on
    from {{ ref('stg_laundering_attempts') }} as s
    join {{ ref('dim_account') }} as a on a.account_key in (s.from_account_key, s.to_account_key)
    join {{ ref('dim_date') }}    as d on d.date_day = s.paid_on and d.period = 'test'
    group by all
)

select
    b.rule_book,
    i.pattern,
    count(distinct i.attempt_id)                                              as schemes,
    count(distinct i.attempt_id) filter (al.account_id is not null)           as schemes_flagged
from involved as i
cross join (select distinct rule_book from {{ ref('chosen_levels') }}) as b
left join {{ ref('fct_alert') }} as al
       on al.rule_book = b.rule_book and al.account_id = i.account_id and al.paid_on = i.paid_on
group by b.rule_book, i.pattern
