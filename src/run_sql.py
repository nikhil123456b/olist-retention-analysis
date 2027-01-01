"""
Run every statement in a SQL file against the DuckDB database and print each result.

Usage:
    python src/run_sql.py <sql_file> [database_file]

Example:
    python src/run_sql.py sql/03_first_order_features.sql olist.duckdb
"""
import sys

import duckdb
import pandas as pd


def main(sql_path: str, db_path: str = "olist.duckdb") -> None:
    pd.set_option("display.width", 200)
    pd.set_option("display.max_columns", 30)
    pd.set_option("display.max_rows", 60)
    con = duckdb.connect(db_path)
    statements = con.extract_statements(open(sql_path).read())
    for number, statement in enumerate(statements, 1):
        result = con.execute(statement)
        print(f"--- statement {number} of {len(statements)} ---")
        if result.description and statement.type == duckdb.StatementType.SELECT:
            print(result.df().to_string(index=False))
        else:
            print("done")
        print()


if __name__ == "__main__":
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    main(*sys.argv[1:3])
