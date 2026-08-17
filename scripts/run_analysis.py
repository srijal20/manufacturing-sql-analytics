"""
Runs the full analysis against an in-memory DuckDB instance and prints
every result table. Lets a reviewer reproduce all findings with:

    python scripts/generate_data.py
    python scripts/run_analysis.py

DuckDB is used here so the project runs with no database server.
The same SQL runs unchanged on PostgreSQL via sql/02_load.sql.
"""

import os
import re
import sys

try:
    import duckdb
except ImportError:
    sys.exit("pip install duckdb pandas")

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
TABLES = [
    "plants",
    "production_lines",
    "batches",
    "downtime_events",
    "maintenance_orders",
    "energy_consumption",
]


def main():
    con = duckdb.connect(":memory:")
    con.execute(open(f"{ROOT}/sql/01_schema.sql").read())

    for t in TABLES:
        con.execute(
            f"INSERT INTO {t} SELECT * FROM read_csv_auto('{ROOT}/data/{t}.csv')"
        )
    print("Loaded:")
    for t in TABLES:
        n = con.execute(f"SELECT COUNT(*) FROM {t}").fetchone()[0]
        print(f"  {t:<22}{n:>8,}")

    sql = open(f"{ROOT}/sql/03_analysis.sql").read()
    blocks = re.split(r"\n-- -+\n(?=-- Q\d+)", sql)

    for block in blocks:
        header = re.search(r"-- (Q\d+)\.(.*)", block)
        if not header:
            continue
        statements = [s for s in block.split(";") if s.strip()]
        for stmt in statements:
            if all(
                (not line.strip()) or line.strip().startswith("--")
                for line in stmt.split("\n")
            ):
                continue
            df = con.execute(stmt).df()
            print(f"\n{'=' * 78}")
            print(f"{header.group(1)}.{header.group(2)}")
            print("=" * 78)
            print(df.to_string(index=False))


if __name__ == "__main__":
    main()
