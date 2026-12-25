-- Which days build history, which days choose the thresholds, and which days are kept for the final measurement?
select
    day::date                      as date_day,
    dayname(day)                   as weekday,
    case
        when day < date '{{ var("tune_from") }}' then 'history'
        when day < date '{{ var("test_from") }}' then 'tune'
        else 'test'
    end                            as period
from generate_series(date '2022-09-01', date '{{ var("last_day") }}', interval 1 day) as days(day)
