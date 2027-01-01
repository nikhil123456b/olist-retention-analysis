# Why don't customers come back? Retention analysis of a real e-commerce marketplace

Most customers of Olist, a Brazilian online marketplace, never place a second order. This project measures how
few return, finds what separates the ones who do, and designs an experiment to test the strongest lead.

**Data:** [Brazilian E-Commerce Public Dataset by Olist](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce)
(Kaggle): 9 linked tables, about 100,000 real orders, 2016 to 2018.
**Tools:** SQL (DuckDB), Python (pandas, statsmodels, seaborn).

## Headline results

| Question | Answer |
|---|---|
| How many customers buy again within 180 days? | **1.98%** (1,112 of 56,194) |
| Is poor delivery the reason? | No. Late delivery has no detectable effect once other factors are included (odds ratio 0.94, p = 0.63). Even on-time, 5-star customers return only about 2% of the time |
| What does go with returning? | A first purchase with 2+ items (2.90% against 1.87%) and certain product categories (about 3% for pet, bed and bath, sports; about 1.4% for consoles, computer accessories, auto) |
| Does spending more matter? | No. Repeat rate is flat across order-value quartiles |
| Can returners be predicted? | Barely. All factors together give an AUC of 0.598 |
| Has retention improved as the business grew? | No. New customers per month grew about ninefold in a year; month-1 retention stayed between 0.4% and 0.7% |

![Monthly cohort retention](reports/figures/cohort_retention.png)

*In no month does even 1% of any cohort buy again.*

## What I did

| Step | What | Write-up |
|---|---|---|
| 1 | **Audited the data** before analysing it: what identifies a row in each table, and where joins go wrong | [01_data_audit.md](docs/01_data_audit.md) |
| 2 | **Defined the metrics.** The data has no "churned" column, so every definition is a choice I had to justify | [02_metric_definitions.md](docs/02_metric_definitions.md) |
| 3 | **Compared returners with non-returners** on their first purchase, one factor at a time, then together in a logistic regression, and built a cohort retention table | [03_findings.md](docs/03_findings.md) |
| 4 | **Designed an experiment** with sample sizes, guardrails and a rollout plan | [04_experiment_design.md](docs/04_experiment_design.md) |

## Decisions that changed the answer

**The customer ID trap.** The data has two customer IDs. `customer_id` is issued new for every order, so counting
repeat buyers on it returns zero. `customer_unique_id` is the person. Every customer-level result here uses the
second.

**A join that multiplied rows 152 times.** Joining 99,441 customers directly to the geolocation table returned
15,083,455 rows with no error. I aggregate every one-to-many table before joining it and check row counts after
each join.

**The repeat rate moved from 3.12% to 1.98% once it was properly defined.** The naive figure counts anyone with
more than one order. Three corrections brought it down:
- only delivered orders count as a purchase;
- 29.7% of apparent "second orders" were placed on the same day as the first, often seconds apart. They are one
  shopping trip split into two orders, so same-day orders are merged;
- every customer gets the same 180 days to return, and only customers who had that full period before the data
  ends are measured.

**A feature that leaked the future.** My first attempt at "category of the first purchase" looked at all of a
customer's orders, so returners' later orders leaked into it. Every first-purchase feature is now restricted to
orders on the first purchase date.

**The experiment's primary metric changed.** I first designed the test around 180-day retention. The numbers
showed that would take about 10 months and 27,000 customers to prove a gain worth under 60,000 reais a year in
goods sold. The test now uses the share of first purchases with 2+ items as its primary metric (baseline 10.91%),
with retention as a secondary read on the same customers.

## Recommendation

Do not build a campaign that targets "likely returners": the data cannot identify them. Test a change to the
first purchase itself. For first-time buyers, show one relevant second-item suggestion at checkout, against the
normal checkout:

- Primary metric: share of first purchases with 2+ items. Detecting a +2 point lift needs 8,234 customers,
  about 6 weeks at the 2018 pace of 6,403 new customers a month.
- Secondary metric: 180-day repeat rate on the same customers. This is what tests whether a broader first basket
  causes people to return, or whether engaged customers simply buy more.
- Guardrails: checkout completion, cancellations and returns, review score, late-delivery rate.

## Limits

- Everything in the findings is an association. The experiment is what would test cause.
- Returners are a small group (1,112), so sub-group results get thin quickly.
- The product-category groups in the model were chosen by looking at the same data, so their effect is overstated.
- The data is from 2017-18 and covers one marketplace.

## Repository

```
├── README.md
├── requirements.txt
├── docs/                      the four write-ups, in reading order
├── sql/
│   ├── 01_audit_checks.sql            keys, join traps, gaps, time coverage
│   ├── 02_metric_definitions.sql      purchase, same-day merge, return window, eligibility
│   ├── 03_first_order_features.sql    builds first_purchase and first_order_features
│   ├── 04_repeat_rate_breakdowns.sql  repeat rate by each first-purchase factor
│   ├── 05_cohort_retention.sql        monthly cohort retention
│   └── 06_second_purchase_value.sql   inputs for the experiment design
├── src/
│   ├── load_data.py           loads the Kaggle CSV files into DuckDB
│   ├── run_sql.py             runs a SQL file and prints each result
│   ├── cohort_heatmap.py      draws the cohort retention heatmap
│   └── retention_model.py     logistic regression, AUC and sample sizes
└── reports/figures/           charts
```

## How to run it

1. Download the dataset from Kaggle and unzip the CSV files into a folder named `data/`.
2. Install the libraries and build the database:
   ```
   pip install -r requirements.txt
   python src/load_data.py data olist.duckdb
   ```
3. Run the SQL files in order. File 03 must run before 04 and 06, because it builds the tables they use.
   ```
   python src/run_sql.py sql/01_audit_checks.sql
   python src/run_sql.py sql/02_metric_definitions.sql
   python src/run_sql.py sql/03_first_order_features.sql
   python src/run_sql.py sql/04_repeat_rate_breakdowns.sql
   python src/run_sql.py sql/05_cohort_retention.sql
   python src/run_sql.py sql/06_second_purchase_value.sql
   ```
4. Draw the heatmap and fit the model:
   ```
   python src/cohort_heatmap.py olist.duckdb reports/figures/cohort_retention.png
   python src/retention_model.py olist.duckdb
   ```

## Author

B Nikhileshwar
