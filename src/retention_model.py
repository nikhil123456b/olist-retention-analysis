"""
Which first-purchase factors still relate to a 180-day return when considered together,
and how large a test would need to be.

Usage:
    python src/retention_model.py [database_file]

Requires the table first_order_features (sql/03_first_order_features.sql).
Results on the Kaggle data are recorded in docs/03_findings.md and docs/04_experiment_design.md.
"""
import sys

import duckdb
import numpy as np
import pandas as pd
import statsmodels.formula.api as smf
from scipy.stats import norm
from sklearn.metrics import roc_auc_score

# Category groups were chosen after looking at repeat rates in this same data,
# so their effect in the model is overstated. See the caveats in docs/03_findings.md.
HIGH = ["bed_bath_table", "sports_leisure", "furniture_decor", "fashion_bags_accessories", "pet_shop"]
LOW = ["cool_stuff", "computers_accessories", "auto", "consoles_games", "luggage_accessories"]


def prepare(df: pd.DataFrame) -> pd.DataFrame:
    """Turn first-purchase features into 0/1 flags. Missing values are treated as 'not in the group'."""
    df = df.copy()
    df["multi_item"] = (df.n_items > 1).fillna(False).astype(int)
    df["multi_order"] = (df.n_orders > 1).fillna(False).astype(int)
    df["low_review"] = (df.review_score <= 2).fillna(False).astype(int)
    df["no_review"] = df.review_score.isna().astype(int)          # 417 customers, kept with their own flag
    df["voucher"] = (df.payment_type == "voucher").fillna(False).astype(int)
    df["sao_paulo"] = (df.customer_state == "SP").fillna(False).astype(int)
    df["inst_7plus"] = (df.max_installments >= 7).fillna(False).astype(int)
    df["is_late"] = df.is_late.fillna(0).astype(int)
    df["log_value"] = np.log(df.order_value.astype(float))
    df["category_group"] = np.where(df.main_category.isin(HIGH), "high",
                                    np.where(df.main_category.isin(LOW), "low", "middle"))
    return df


def fit(df: pd.DataFrame):
    formula = """returned_180 ~ multi_item + multi_order + is_late + low_review + no_review + voucher
                 + sao_paulo + inst_7plus + log_value + C(category_group, Treatment('middle'))"""
    model = smf.logit(formula, data=df).fit(disp=False)
    table = pd.DataFrame({
        "odds_ratio": np.exp(model.params),
        "ci_low": np.exp(model.conf_int()[0]),
        "ci_high": np.exp(model.conf_int()[1]),
        "p_value": model.pvalues,
    }).round(3)
    auc = roc_auc_score(df.returned_180, model.predict(df))
    return table, auc


def n_per_arm(p1: float, p2: float, alpha: float = 0.05, power: float = 0.80) -> int:
    """Sample size per arm for a two-sided test of two proportions."""
    za, zb = norm.ppf(1 - alpha / 2), norm.ppf(power)
    pbar = (p1 + p2) / 2
    top = (za * np.sqrt(2 * pbar * (1 - pbar)) + zb * np.sqrt(p1 * (1 - p1) + p2 * (1 - p2))) ** 2
    return int(np.ceil(top / (p1 - p2) ** 2))


def main(db_path: str = "olist.duckdb") -> None:
    con = duckdb.connect(db_path, read_only=True)
    df = prepare(con.sql("SELECT * FROM first_order_features").df())

    table, auc = fit(df)
    print(table.to_string())
    print(f"\nAUC: {auc:.3f}   customers: {len(df):,}   returners: {int(df.returned_180.sum()):,}")

    print("\nSample size, secondary metric (180-day repeat rate)")
    base = df.returned_180.mean()
    for lift in (0.0025, 0.005, 0.01):
        print(f"  {base:.2%} -> {base + lift:.2%}: {n_per_arm(base, base + lift):,} per arm")

    print("\nSample size, primary metric (share of first purchases with 2+ items)")
    base = df.multi_item.mean()
    for lift in (0.01, 0.015, 0.02, 0.03):
        print(f"  {base:.2%} -> {base + lift:.2%}: {n_per_arm(base, base + lift):,} per arm")


if __name__ == "__main__":
    main(*sys.argv[1:2])
