"""Export the results to results/*.json, draw the chart and fill the numbers into README.md. All maths lives in the SQL models."""
import json
import pathlib

import duckdb
import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt

ROOT = pathlib.Path(__file__).resolve().parents[1]
con = duckdb.connect(str(ROOT / "aml.duckdb"), read_only=True)


def rows(sql):
    cur = con.execute(sql)
    names = [d[0] for d in cur.description]
    return [dict(zip(names, r)) for r in cur.fetchall()]


def save(name, data):
    (ROOT / "results" / name).write_text(json.dumps(data, indent=2, default=str) + "\n")


books = rows("from rule_book_comparison order by period, rule_book")
rules = rows("from rule_performance order by period, rule_id, level")
unique = rows("from rule_unique_value order by period, rule_book, rule_id")
shuffled = rows("""select rule_book, avg(times_better_than_random) as average, min(times_better_than_random) as lowest,
                   max(times_better_than_random) as highest from shuffled_label_control group by all order by all""")
schemes = rows("""select rule_book, sum(schemes)::int as schemes, sum(schemes_flagged)::int as schemes_flagged
                  from scheme_capture group by all order by all""")
overlap = rows("""
    select count(*) filter (books = 1 and book = 'starting') as lost, count(*) filter (books = 1 and book = 'tuned') as gained
    from (select account_id, paid_on, count(*) as books, min(rule_book) as book from fct_alert
          where period = 'test' and is_suspicious group by all)""")[0]
source = rows("""
    with raw as (from read_parquet('data/transactions.parquet')),
    accounts as (select from_bank, from_account from raw union select to_bank, to_account from raw)
    select count(*)                                                                 as transactions,
           count(*) filter (is_laundering = 1)                                      as laundering_transactions,
           (select count(*) from accounts)                                          as accounts,
           avg((payment_format = 'ACH')::int) filter (is_laundering = 1)            as ach_share_of_laundering,
           avg((payment_format = 'ACH')::int)                                       as ach_share_of_all,
           count(*) filter (ts::date > date '2022-09-10')                           as leftover_rows
    from raw""")[0]
save("rule_books.json", books)
save("rules.json", rules)
save("rule_unique_value.json", unique)
save("controls.json", {"shuffled_labels": shuffled, "source_totals": source, "schemes": schemes, "finds_lost_and_gained": overlap})

old, new = [next(b for b in books if b["period"] == "test" and b["rule_book"] == k) for k in ("starting", "tuned")]
tune_new = next(b for b in books if b["period"] == "tune" and b["rule_book"] == "tuned")
u = {(r["rule_book"], r["rule_id"]): r for r in unique if r["period"] == "test"}
n = lambda x: f"{x:,.0f}"
p = lambda x, d=1: f"{100 * x:.{d}f}%"
values = {
    "reduction": p(new["alert_reduction"], 0), "reduction_tune": p(tune_new["alert_reduction"], 0),
    "old_alerts": n(old["alerts"]), "new_alerts": n(new["alerts"]),
    "old_true": n(old["true_alerts"]), "new_true": n(new["true_alerts"]), "suspicious": n(old["suspicious_days"]),
    "old_capture": p(old["capture_rate"]), "new_capture": p(new["capture_rate"]),
    "old_per_find": n(old["alerts_per_find"]), "new_per_find": n(new["alerts_per_find"]),
    "old_precision": p(old["precision_rate"]), "new_precision": p(new["precision_rate"]),
    "lost": n(overlap["lost"]), "gained": n(overlap["gained"]),
    "schemes": n(schemes[0]["schemes"]), "old_schemes": n(schemes[0]["schemes_flagged"]), "new_schemes": n(schemes[1]["schemes_flagged"]),
    "fan_only": n(u["starting", "R3"]["alerts_only_this_rule"]), "fan_finds": n(u["starting", "R3"]["finds_only_this_rule"]),
    "limit_only": n(u["starting", "R1"]["alerts_only_this_rule"]), "limit_finds": n(u["starting", "R1"]["finds_only_this_rule"]),
    "round_alerts": n(u["starting", "R5"]["alerts"]),
    "shuffle_old": f"{shuffled[0]['average']:.2f}", "shuffle_new": f"{shuffled[1]['average']:.2f}",
    "real_old": f"{old['precision_rate'] / (old['suspicious_days'] / old['account_days']):.1f}",
    "real_new": f"{new['precision_rate'] / (new['suspicious_days'] / new['account_days']):.1f}",
    "transactions": n(source["transactions"]), "accounts": n(source["accounts"]), "laundering": n(source["laundering_transactions"]),
    "ach_laundering": p(source["ach_share_of_laundering"], 0), "ach_all": p(source["ach_share_of_all"], 0),
    "leftover": n(source["leftover_rows"]),
}
readme = (ROOT / "docs" / "README.template.md").read_text()
for key, value in values.items():
    readme = readme.replace("{{" + key + "}}", value)
assert "{{" not in readme, "unfilled placeholder in README"
(ROOT / "README.md").write_text(readme)

INK, SOFT, GREY, BLUE = "#191919", "#666666", "#b5b5b5", "#257de0"
plt.rcParams.update({"font.family": ["Helvetica Neue", "Arial", "DejaVu Sans"], "font.size": 12})
fig, axes = plt.subplots(1, 2, figsize=(9.6, 3.1), sharey=True)
for ax, key, title in zip(axes, ("alerts", "true_alerts"), ("Alerts to investigate", "Suspicious account-days found")):
    vals = [old[key], new[key]]
    ax.barh([1, 0], vals, height=0.46, color=[GREY, BLUE])
    for y, v in zip([1, 0], vals):
        ax.text(v + max(vals) * 0.02, y, n(v), va="center", color=INK, fontsize=14, fontweight="bold")
    ax.set_title(title, loc="left", color=INK, fontsize=12.5)
    ax.set_xlim(0, max(vals) * 1.22)
    ax.set_xticks([])
    ax.set_yticks([1, 0], ["Starting\nthresholds", "Tuned\nthresholds"], color=INK)
    ax.tick_params(length=0)
    for side in ("top", "right", "bottom"):
        ax.spines[side].set_visible(False)
    ax.spines["left"].set_color("#d9d9d9")
fig.text(0.01, 0.01, "Test days 8-10 September 2022, synthetic IBM data. Thresholds were chosen on 3-7 September.", color=SOFT, fontsize=10)
fig.tight_layout(rect=(0, 0.07, 1, 1), w_pad=3)
fig.savefig(ROOT / "docs" / "alerts.png", dpi=170, facecolor="white")
print(json.dumps(values, indent=1))
