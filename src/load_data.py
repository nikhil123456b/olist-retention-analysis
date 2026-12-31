"""
Load the nine Olist CSV files into a DuckDB database file.

Usage:
    python src/load_data.py <folder_with_csv_files> [database_file]

Example:
    python src/load_data.py data olist.duckdb

The CSV files come from Kaggle: "Brazilian E-Commerce Public Dataset by Olist".
They are not stored in this repository.
"""
import glob
import os
import sys

import duckdb

TABLE_NAMES = {
    "olist_customers_dataset": "customers",
    "olist_orders_dataset": "orders",
    "olist_order_items_dataset": "order_items",
    "olist_order_payments_dataset": "payments",
    "olist_order_reviews_dataset": "reviews",
    "olist_products_dataset": "products",
    "olist_sellers_dataset": "sellers",
    "olist_geolocation_dataset": "geolocation",
    "product_category_name_translation": "category_translation",
}


def load(data_dir: str, db_path: str = "olist.duckdb") -> duckdb.DuckDBPyConnection:
    con = duckdb.connect(db_path)
    for path in sorted(glob.glob(os.path.join(data_dir, "*.csv"))):
        stem = os.path.basename(path).replace(".csv", "")
        if stem not in TABLE_NAMES:
            continue
        table = TABLE_NAMES[stem]
        con.execute(f"CREATE OR REPLACE TABLE {table} AS SELECT * FROM read_csv_auto('{path}')")
        rows = con.execute(f"SELECT COUNT(*) FROM {table}").fetchone()[0]
        print(f"{table:<22} {rows:>10,} rows")
    return con


if __name__ == "__main__":
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    load(sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else "olist.duckdb")
