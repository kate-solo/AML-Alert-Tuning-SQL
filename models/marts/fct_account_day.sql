-- What did each account look like at the end of each day? One row per active account and day, with the seven
-- measurements the monitoring rules need. Every window looks back only, never forward.
with daily as (
    select
        account_id,
        paid_on,
        count(*) filter (amount_usd >= 8000 and amount_usd < 10000 and not is_own_transfer) as near_limit_payments,
        count(*) filter (amount >= 1000 and amount % 1000 = 0 and not is_own_transfer)      as round_payments,
        coalesce(sum(amount_usd) filter (direction = 'in'  and not is_own_transfer), 0)     as usd_in,
        coalesce(sum(amount_usd) filter (direction = 'out' and not is_own_transfer), 0)     as usd_out,
        bool_or(is_laundering)                                                              as is_suspicious
    from {{ ref('fct_movements') }}
    group by account_id, paid_on
),

rolling as (
    select
        *,
        sum(near_limit_payments) over last_3_days as near_limit_payments_3d,
        sum(round_payments)      over last_3_days as round_payments_3d,
        sum(usd_in)              over last_2_days as usd_in_2d,
        sum(usd_out)             over last_2_days as usd_out_2d
    from daily
    window
        last_2_days as (partition by account_id order by paid_on range between interval 1 day preceding and current row),
        last_3_days as (partition by account_id order by paid_on range between interval 2 days preceding and current row)
),

-- Counting different counterparties over three days cannot be summed from daily counts, so each contact is
-- copied to the two following days and counted once per day.
contacts as (
    select account_id, counterparty_id, direction, currency, paid_on, sum(amount_usd) as amount_usd
    from {{ ref('fct_movements') }}
    where not is_own_transfer
    group by account_id, counterparty_id, direction, currency, paid_on
),

network as (
    select
        account_id,
        (paid_on + days_later)::date                                as paid_on,
        count(distinct counterparty_id) filter (direction = 'out')  as recipients_3d,
        count(distinct counterparty_id) filter (direction = 'in')   as senders_3d,
        count(distinct currency)                                    as currencies_3d
    from contacts
    cross join (values (0), (1), (2)) as shift(days_later)
    group by account_id, paid_on + days_later
),

first_contacts as (
    select account_id, paid_on, count(*) as new_counterparties
    from (
        select
            account_id,
            paid_on,
            sum(amount_usd)                                                          as amount_usd,
            row_number() over (partition by account_id, counterparty_id order by paid_on) as nth_day_together
        from contacts
        group by account_id, counterparty_id, paid_on
    )
    where nth_day_together = 1 and amount_usd >= 1000
    group by account_id, paid_on
)

select
    r.account_id,
    r.paid_on,
    d.period,
    r.near_limit_payments_3d::int                                                    as near_limit_payments_3d,
    case when least(r.usd_in_2d, r.usd_out_2d) >= 0.8 * greatest(r.usd_in_2d, r.usd_out_2d)
         then least(r.usd_in_2d, r.usd_out_2d) else 0 end                            as passed_through_usd_2d,
    coalesce(n.recipients_3d, 0)::int                                                as recipients_3d,
    coalesce(n.senders_3d, 0)::int                                                   as senders_3d,
    r.round_payments_3d::int                                                         as round_payments_3d,
    coalesce(f.new_counterparties, 0)::int                                           as new_counterparties,
    coalesce(n.currencies_3d, 0)::int                                                as currencies_3d,
    r.is_suspicious
from rolling as r
join {{ ref('dim_date') }}     as d on d.date_day = r.paid_on
left join network              as n on n.account_id = r.account_id and n.paid_on = r.paid_on
left join first_contacts       as f on f.account_id = r.account_id and f.paid_on = r.paid_on
