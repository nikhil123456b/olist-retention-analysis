# 03. Findings: what separates the 2% who return

Population: 56,194 eligible customers (first delivered purchase between 1 January 2017 and 4 March 2018).
Outcome: bought again on a later date within 180 days. 1,112 did, a repeat rate of **1.98%**.
Definitions are in [02_metric_definitions.md](02_metric_definitions.md).

Queries: [`sql/03_first_order_features.sql`](../sql/03_first_order_features.sql),
[`sql/04_repeat_rate_breakdowns.sql`](../sql/04_repeat_rate_breakdowns.sql),
[`sql/05_cohort_retention.sql`](../sql/05_cohort_retention.sql). Model: [`src/retention_model.py`](../src/retention_model.py).

## Summary

1. **Delivery and reviews barely matter.** Customers whose first order arrived on time and who gave 5 stars
   still return only about 2% of the time. Late delivery has no detectable effect once other factors are included.
2. **What and how much a customer buys first matters more.** Two or more items in the first purchase, and
   certain product categories, go with clearly higher repeat rates.
3. **How much they spend does not matter.** Repeat rate is flat across order-value quartiles.
4. **Nothing in this data predicts returners well.** All factors together give an AUC of 0.598. They shift the
   odds; they cannot identify who will come back.
5. **Retention has not improved over time.** In no month does even 1% of any cohort buy again.

## 1. One factor at a time

Every feature describes the first purchase only. All rates are 180-day repeat rates.

| Factor | Group | Customers | Returners | Repeat rate |
|---|---|---|---|---|
| Items in first purchase | 1 item | 50,062 | 934 | 1.87% |
| | 2+ items | 6,132 | 178 | **2.90%** |
| Orders on the first day | 1 order | 55,515 | 1,077 | 1.94% |
| | 2+ orders | 679 | 35 | **5.15%** |
| Delivery | On time | 51,622 | 1,036 | 2.01% |
| | Late | 4,572 | 76 | 1.66% |
| Review score | 1 star | 5,695 | 98 | 1.72% |
| | 2 stars | 1,799 | 28 | 1.56% |
| | 3 stars | 4,896 | 94 | 1.92% |
| | 4 stars | 11,194 | 205 | 1.83% |
| | 5 stars | 32,193 | 682 | 2.12% |
| | No review | 417 | 5 | 1.20% |
| Payment type | Voucher | 1,834 | 48 | 2.62% |
| | Boleto | 11,735 | 239 | 2.04% |
| | Credit card | 42,042 | 814 | 1.94% |
| | Debit card | 583 | 11 | 1.89% |
| Instalments | 1 | 26,884 | 523 | 1.95% |
| | 2-6 | 22,233 | 413 | 1.86% |
| | 7+ | 7,077 | 176 | 2.49% |
| Customer state | São Paulo (SP) | 22,310 | 498 | 2.23% |
| | All other states | 33,884 | 614 | 1.81% |
| Order value quartile | 1 (10 to 62) | 14,049 | 280 | 1.99% |
| | 2 (62 to 105) | 14,049 | 254 | 1.81% |
| | 3 (105 to 176) | 14,048 | 274 | 1.95% |
| | 4 (176 and above) | 14,048 | 304 | 2.16% |

### Product category (main category of the first purchase, groups of 500+ customers)

| Category | Customers | Returners | Repeat rate |
|---|---|---|---|
| fashion_bags_accessories | 1,150 | 36 | 3.13% |
| pet_shop | 834 | 25 | 3.00% |
| bed_bath_table | 5,454 | 147 | 2.70% |
| sports_leisure | 4,564 | 120 | 2.63% |
| furniture_decor | 3,731 | 92 | 2.47% |
| perfumery | 1,977 | 41 | 2.07% |
| garden_tools | 2,315 | 48 | 2.07% |
| health_beauty | 4,402 | 86 | 1.95% |
| baby | 1,502 | 29 | 1.93% |
| watches_gifts | 2,670 | 49 | 1.84% |
| telephony | 2,621 | 46 | 1.76% |
| toys | 2,640 | 46 | 1.74% |
| electronics | 1,420 | 24 | 1.69% |
| housewares | 2,941 | 49 | 1.67% |
| unknown | 1,027 | 17 | 1.66% |
| office_furniture | 793 | 13 | 1.64% |
| stationery | 1,384 | 22 | 1.59% |
| computers_accessories | 3,868 | 59 | 1.53% |
| auto | 1,916 | 29 | 1.51% |
| luggage_accessories | 707 | 10 | 1.41% |
| consoles_games | 734 | 10 | 1.36% |
| cool_stuff | 2,601 | 27 | 1.04% |

Categories people use up or add to (pet supplies, bed and bath, sports, fashion accessories) sit near 3%.
One-off purchases (consoles, computer accessories, auto parts, luggage) sit near 1.4%.

Notes on small groups: the 2+ orders group has only 35 returners, so 5.15% is indicative. State results other
than São Paulo rest on too few returners to read.

## 2. All factors together

A logistic regression on all 56,194 customers checks which factors still matter when the others are held equal.
An odds ratio above 1 means higher odds of returning.

| Factor | Odds ratio | 95% range | p-value | Reading |
|---|---|---|---|---|
| 2+ orders on first day | 1.91 | 1.31 to 2.79 | 0.001 | Holds; wide range, small group |
| 2+ items | 1.43 | 1.18 to 1.72 | <0.001 | Holds |
| High-return categories | 1.42 | 1.25 to 1.62 | <0.001 | Holds (see caveat) |
| Low-return categories | 0.76 | 0.63 to 0.92 | 0.005 | Holds (see caveat) |
| 7+ instalments | 1.37 | 1.15 to 1.64 | <0.001 | Holds |
| São Paulo | 1.21 | 1.07 to 1.36 | 0.002 | Holds, modest |
| Voucher | 1.37 | 1.02 to 1.83 | 0.039 | Borderline |
| Low review (1-2 stars) | 0.80 | 0.65 to 0.98 | 0.027 | Borderline, small |
| Late delivery | 0.94 | 0.73 to 1.21 | 0.628 | No detectable effect |
| Order value (log) | 0.93 | 0.86 to 1.01 | 0.104 | No detectable effect |
| No review | 0.56 | 0.23 to 1.36 | 0.202 | Too few customers to tell |

Category groups: high = bed_bath_table, sports_leisure, furniture_decor, fashion_bags_accessories, pet_shop;
low = cool_stuff, computers_accessories, auto, consoles_games, luggage_accessories; all others are the baseline.

What this adds to section 1:
- **Basket breadth and category both survive together.** It is not simply that bed-and-bath shoppers buy more items.
- **Late delivery does not survive.** On its own it showed 1.66% against 2.01%. In the model its range runs from
  0.73 to 1.21. Late deliveries lead to low reviews, so the accurate statement is that lateness adds nothing
  beyond what the review score already captures.
- **Model AUC is 0.598**, where 0.5 is chance. The factors are real but weak. They cannot be used to target
  likely returners.
- On a 2% base rate, an odds ratio of 1.4 means roughly 2.8% against 2.0%. Real, and small in absolute terms.

## 3. Cohort retention

![Monthly cohort retention](../reports/figures/cohort_retention.png)

- **Month 1 is the most likely month to return**, at about 0.4% to 0.7% of a cohort.
- **After month 1 there is one drop, then a long flat tail** of 0.1% to 0.3% a month out to month 12. This agrees
  with the gap analysis: median 74 days to a second purchase, and a quarter take longer than 174 days.
- **Later cohorts are not better, although the business grew about ninefold.** New customers per month rose from
  718 in January 2017 to 6,843 in January 2018. Month-1 retention for April to July 2018 (0.43% to 0.59%) still
  matches April to July 2017 (0.46% to 0.62%). Cohorts from December 2017 to February 2018 dip to 0.21% to 0.35%.
- **No cell reaches 1%.**
- Early cohorts are small. The January 2017 cohort has 718 customers, so one customer is 0.14 points and its
  values move in steps. They should not be over-read. Cohorts from January to July 2018 average 6,403 new
  customers a month.

## 4. Caveats

- **Associations, not causes.** Customers who buy several items may simply be more engaged people. Only an
  experiment can separate the two ([04_experiment_design.md](04_experiment_design.md)).
- **The category groups were chosen by looking at the same data**, so their effect is overstated.
- **Eleven factors were tested.** Borderline results (voucher, low review) could be chance.
- **Small outcome group.** 1,112 returners; sub-groups get thin quickly.
- **What I expected and did not find:** that late delivery and poor reviews would be the main reasons customers
  do not come back. The data does not support that.
