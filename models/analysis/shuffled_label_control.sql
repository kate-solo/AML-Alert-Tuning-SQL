-- Sanity check: throw away the real labels and call account-days "suspicious" at random, at the same overall rate,
-- 20 times. If the rules really find laundering, their advantage over chance must disappear here.
with days as (
    select
        d.account_id,
        d.paid_on,
        avg(d.is_suspicious::int) over ()              as suspicious_rate,
        s.account_id is not null                       as alerted_starting,
        t.account_id is not null                       as alerted_tuned
    from {{ ref('fct_account_day') }} as d
    left join {{ ref('fct_alert') }}  as s on s.rule_book = 'starting' and s.account_id = d.account_id and s.paid_on = d.paid_on
    left join {{ ref('fct_alert') }}  as t on t.rule_book = 'tuned'    and t.account_id = d.account_id and t.paid_on = d.paid_on
    where d.period = 'test'
),

shuffled as (
    select
        repeat_no,
        alerted_starting,
        alerted_tuned,
        hash(account_id, paid_on, repeat_no) % 1000000 < suspicious_rate * 1000000 as random_label
    from days
    cross join generate_series(1, 20) as repeats(repeat_no)
),

per_book as (
    unpivot (
        select
            repeat_no,
            avg(random_label::int)                                    as overall_rate,
            avg(random_label::int) filter (alerted_starting)          as starting,
            avg(random_label::int) filter (alerted_tuned)             as tuned
        from shuffled
        group by repeat_no
    )
    on starting, tuned into name rule_book value precision_rate
)

select rule_book, repeat_no, precision_rate, precision_rate / overall_rate as times_better_than_random
from per_book
