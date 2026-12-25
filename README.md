# AML alert tuning in SQL

**Business question:** how many empty money-laundering alerts can a bank remove without missing more real cases? Tested on **synthetic** data, IBM's public AML simulation.

## Answer: 59% fewer alerts, for practically the same number of finds

On three days the thresholds had never seen, the work list fell from 77,696 to 32,078 alerts, while suspicious account-days found went from 872 to 866. This shows the method, not what a real bank would save.

![Alerts and finds before and after tuning](docs/alerts.png)

## What I would recommend

1. **Stop using "pays many accounts" as an alert on its own.** It was the only reason for 21,214 alerts and 77 finds in three days. Keep it as context on the case screen.
2. **Raise the "just under 10,000 USD" rule from 3 to 10 payments in three days**, and spend part of the saved time on two sharper rules: money arriving from 4 accounts instead of 5, and 2 new counterparties in a day instead of 3. At 10 the rule is almost silent, so compliance must confirm that legal reporting duties around the limit are covered elsewhere.
3. **Sample the removed alerts every month before trusting the change.** The new rules find 115 suspicious account-days the old ones missed, but lose 121 that the old ones caught.

## Data model

```
stg_transactions ──► dim_account, dim_currency, dim_date
        └──────────► fct_movements      one row per payment and side (in / out)
                         └► fct_account_day   one row per account and day, 7 measures  ◄── alert unit
                                └► fct_rule_level ◄── rule_levels.csv (all thresholds)
                                       ├► threshold_search    tuning days only
                                       └► fct_alert           the work list, per rule book
```

Seven rules: payments just under 10,000 USD, money in and straight out, fan-out, fan-in, round amounts, burst of new counterparties, several currencies.

## Three queries worth opening

- [`fct_account_day.sql`](models/marts/fct_account_day.sql): rolling 2 and 3 day windows that only look back, and a distinct count over three days, which cannot be summed from daily counts.
- [`threshold_search.sql`](models/analysis/threshold_search.sql): scores every combination of thresholds in one query by first grouping account-days that break the rules in the same way.
- [`rule_unique_value.sql`](models/analysis/rule_unique_value.sql): what would we lose if this rule were switched off?

## How it was checked

| Check | Result |
|---|---|
| Totals against IBM's published figures (5M payments, 515K accounts, 5.1K laundering) | 5,078,345 / 515,088 / 5,177 |
| Thresholds chosen on 3-7 September, measured on 8-10 September | alerts fell 56% on the tuning days, 59% on the test days |
| Random labels instead of real ones | advantage over chance drops from 3.4x and 8.2x to 1.01x and 1.01x |
| Same payments doubled on purpose | the totals test fails, as it should (`scripts/negative_control.sh`) |
| Whole laundering schemes with at least one participant flagged | 181 of 208 before, 181 of 208 after |

The starting thresholds were committed before any rule was compared with the labels; by then I had only seen label totals by day, payment type and currency. The selection was committed before I looked at the test-day results.

## Limits

- The rules find 36.7% of suspicious account-days (before: 37.0%), and 2.7% of alerts are real. It still takes 37 alerts to make one find (before: 89).
- The saving depends on where you start. The starting thresholds are my own round numbers, not a bank's settings.
- I refined the threshold steps once, still on the tuning days only: the first, coarser search cut alerts by 34% there, the final one by 56%.
- 87% of laundering here moves by ACH transfer, against 12% of all payments. Filtering on that would look brilliant and mean nothing in a real bank, so no rule uses it.
- The simulator stops on 10 September; 1,108 later rows are mostly the tails of laundering chains and were left out, because just being there gives the answer away.
- The round-amount rule could not be judged: only 27 alerts in the test days.

## Run it

```bash
pip install -r requirements.txt
python scripts/download.py && dbt build --profiles-dir .
python scripts/report.py
```

Needs about 1 GB of disk and 5 minutes. For a quick try without the download, use the sample command in [the CI file](.github/workflows/ci.yml).

## Data and licence

[IBM Transactions for Anti Money Laundering](https://www.kaggle.com/datasets/ealtman2019/ibm-transactions-for-anti-money-laundering-aml), file HI-Small, by Erik Altman (IBM), Community Data License Agreement - Sharing 1.0. Paper: [arXiv 2306.16424](https://arxiv.org/abs/2306.16424). The raw file is not stored here; `data/sample` is a small extract under the same agreement. Code: MIT.

Independent portfolio project. It does not use any employer's data or systems.
