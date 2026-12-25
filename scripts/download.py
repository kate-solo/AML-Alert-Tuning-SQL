"""Download the IBM AML files (no login needed), convert to Parquet, delete the raw CSV."""
import csv
import pathlib
import re
import subprocess

import duckdb

BASE = ("https://www.kaggle.com/api/v1/datasets/download/ealtman2019/"
        "ibm-transactions-for-anti-money-laundering-aml?file_name=")
DATA = pathlib.Path(__file__).resolve().parents[1] / "data"
RAW = DATA / "raw"
COLS = ["ts", "from_bank", "from_account", "to_bank", "to_account", "amount_received",
        "receiving_currency", "amount_paid", "payment_currency", "payment_format", "is_laundering"]


def fetch(name):
    path = RAW / name
    if not path.exists():
        subprocess.run(["curl", "-fsSL", BASE + name, "-o", str(path)], check=True)
    return path


def to_parquet(csv_path, out, cols, skip):
    casts = {"ts": "strptime(ts, '%Y/%m/%d %H:%M')", "amount_received": "amount_received::decimal(20,6)",
             "amount_paid": "amount_paid::decimal(20,6)", "is_laundering": "is_laundering::tinyint",
             "attempt_id": "attempt_id::int"}
    select = ", ".join(f"{casts.get(c, c)} as {c}" for c in cols)
    con = duckdb.connect()
    con.execute("set memory_limit='1500MB'")
    con.execute(f"copy (select {select} from read_csv('{csv_path}', header=false, skip={skip}, "
                f"all_varchar=true, names={cols})) to '{out}' (compression zstd)")


def main():
    RAW.mkdir(parents=True, exist_ok=True)
    # Pattern file: blocks of rows between BEGIN and END lines. Give every block an id.
    flat = RAW / "attempts.csv"
    attempt_id, pattern = 0, None
    with open(fetch("HI-Small_Patterns.txt")) as src, open(flat, "w", newline="") as dst:
        writer = csv.writer(dst)
        for line in src:
            begin = re.match(r"BEGIN LAUNDERING ATTEMPT - ([A-Z-]+)", line)
            if begin:
                attempt_id, pattern = attempt_id + 1, begin.group(1)
            elif line[:2] == "20":
                writer.writerow([attempt_id, pattern, *line.strip().split(",")])
    to_parquet(flat, DATA / "laundering_attempts.parquet", ["attempt_id", "pattern", *COLS], 0)

    out = DATA / "transactions.parquet"
    if not out.exists():
        trans = fetch("HI-Small_Trans.csv")
        to_parquet(trans, out, COLS, 1)
        trans.unlink()


if __name__ == "__main__":
    main()
