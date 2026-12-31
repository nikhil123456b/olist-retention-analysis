"""
Draw the monthly cohort retention heatmap.

Usage:
    python src/cohort_heatmap.py [database_file] [output_png]

Example:
    python src/cohort_heatmap.py olist.duckdb reports/figures/cohort_retention.png

Runs sql/05_cohort_retention.sql against the DuckDB file created by src/load_data.py.
Row labels include the cohort size, because early cohorts are small: in a cohort of about
700 customers a single person is 0.14 percentage points.
"""
import os
import sys

import duckdb
import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt
import pandas as pd
import seaborn as sns

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def main(db_path: str = "olist.duckdb", out_path: str = "reports/figures/cohort_retention.png") -> None:
    con = duckdb.connect(db_path, read_only=True)
    query = open(os.path.join(ROOT, "sql", "05_cohort_retention.sql")).read()
    cohort = con.sql(query).df()
    cohort["cohort_month"] = pd.to_datetime(cohort["cohort_month"])

    # checks: offset 0 is 100% for every cohort
    assert (cohort.loc[cohort.month_offset == 0, "retention_pct"] == 100).all()

    sizes = cohort[cohort.month_offset == 0].set_index("cohort_month").customers
    pivot = cohort[cohort.month_offset.between(1, 12)].pivot(
        index="cohort_month", columns="month_offset", values="retention_pct"
    )
    pivot.index = [f"{d:%Y-%m}  (n={sizes[d]:,})" for d in pivot.index]

    plt.figure(figsize=(12, 7.5))
    sns.heatmap(pivot, annot=True, fmt=".2f", cmap="Blues", linewidths=0.5, linecolor="white",
                cbar_kws={"label": "% of cohort purchasing in that month"})
    plt.title("Monthly cohort retention: % of each cohort buying again, by months since first purchase")
    plt.xlabel("Months since first purchase")
    plt.ylabel("First purchase month (cohort size)")
    plt.tight_layout()
    os.makedirs(os.path.dirname(out_path) or ".", exist_ok=True)
    plt.savefig(out_path, dpi=150)
    print(f"saved {out_path}")


if __name__ == "__main__":
    main(*sys.argv[1:3])
