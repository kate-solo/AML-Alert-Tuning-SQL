#!/bin/bash
# Prove that the checks can fail: double 2% of the payments and expect the published-totals test to break.
set -uo pipefail
cd "$(dirname "$0")/.."
python - <<'P'
import duckdb
c = duckdb.connect(); c.execute("set memory_limit='1500MB'")
t = "read_parquet('data/transactions.parquet')"
c.execute(f"copy (from {t} union all from {t} where hash(ts, from_account, to_account, amount_paid) % 50 = 0) "
          "to 'data/broken.parquet' (compression zstd)")
P
dbt test --profiles-dir . --select published_totals --vars '{transactions_path: data/broken.parquet}'
status=$?
rm -f data/broken.parquet
if [ $status -eq 0 ]; then echo "PROBLEM: the test passed on broken data"; exit 1; fi
echo "OK: the test fails on broken data, as it should"
