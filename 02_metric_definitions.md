# 02. Metric definitions

The dataset has no "churned" column. Olist is a marketplace with no subscription, so whether a customer has left
is a definition I had to choose. This file records each choice, the evidence behind it and what it costs.

Queries: [`sql/02_metric_definitions.sql`](../sql/02_metric_definitions.sql)

## Summary

| Metric | Definition |
|---|---|
| Purchase | An order with status `delivered`, placed between 1 January 2017 and 31 August 2018 |
| Purchase occasion | All of a customer's purchases on the same calendar date count as one occasion |
| Customer | One `customer_unique_id` |
| Repeat purchase | A second purchase occasion on a later date than the first |
| Return window | 180 days from the first purchase date |
| Eligible customer | First purchase on or before 4 March 2018, so the full 180 days fall inside the data |
| Churned | An eligible customer with no repeat purchase within 180 days of the first |
| 180-day repeat rate | Eligible customers who returned within 180 days / eligible customers |

**Result: 1,112 of 56,194 eligible customers returned within 180 days. Repeat rate 1.98%, churn rate 98.02%.**

## Decision 1: only delivered orders count as a purchase

The question is whether customers come back after their experience with Olist. Only a delivered order gives a
complete experience: delivery time, the product itself and a review.

- Delivered orders: 96,478 orders, 97.02% of all orders (query 1.1).
- Cost: a customer whose only order was canceled or never arrived is not in the analysis at all.

## Decision 2: same-day orders are one purchase occasion

Counting every delivered order separately gave 2,789 customers with a second order. But 29.7% of those second
orders were placed on the same calendar date as the first.

I pulled the underlying orders. Many pairs have timestamps one second apart or identical, and others are minutes
apart in the same evening. These are one shopping trip recorded as two orders, not a customer coming back.

- Rule: one row per customer per purchase date, then count dates.
- Effect: real repeat customers fall from 2,789 to **2,005**.
- Limitation: two orders placed either side of midnight count as two occasions. This is rare and I accepted it
  to keep the rule simple.

## Decision 3: a 180-day return window

For the 2,005 customers who bought again on a later date, days from first to second purchase:

| Median | 75th percentile | 90th percentile |
|---|---|---|
| 74 days | 174 days | 284 days |

Returns are spread over many months, so any window is a trade-off between capturing returns and keeping enough
customers who had the full window before the data ends.

| Window | Share of real returns captured | Eligible customers | Returned | Repeat rate |
|---|---|---|---|---|
| 90 days | 55.1% | 75,448 | 981 | 1.30% |
| **180 days** | **76.2%** | **56,194** | **1,112** | **1.98%** |
| 365 days | 96.1% | 21,404 | 713 | 3.33% |

I chose 180 days:
- 90 days misses almost half of the customers who do eventually return.
- 365 days can only be measured on customers who first bought by August 2017, 8 months of an earlier and much
  smaller Olist.
- 180 days captures three quarters of returns across 14 months of first purchases, with 1,112 returners to
  compare against non-returners.

The 365-day rate (3.33%) is reported as a secondary figure. It shows the ceiling.

## Decision 4: who is eligible

The data ends on 31 August 2018. A customer who first bought in July 2018 had only weeks to return, so counting
them as churned would be unfair (right-censoring). Only customers whose first purchase was on or before
**4 March 2018** (180 days before the end of the window) are measured.

## Why the headline moved from 3.12% to 1.98%

The audit's first figure was 3.12% of customers with more than one order. The defined metric is 1.98%. The
difference comes from three corrections:

| Correction | Effect |
|---|---|
| Delivered orders only, inside the analysis window | Removes canceled orders and unreliable edge months |
| Same-day orders merged into one occasion | Removes split orders that looked like repeat purchases |
| Fixed 180-day window on eligible customers only | Gives every customer the same time to return |

## What this means for the rest of the project

Under every window, fewer than 4 in 100 customers come back. Nearly everyone churns, so asking "who churns" has
little to separate. The useful question is: **what is different about the 2% who return?**

## Limitations

- The 180-day window misses about 24% of customers who return later, so the churn rate is slightly overstated.
- Returners are a small group (1,112). Comparisons across many sub-groups will have small counts.
- Customers are identified by `customer_unique_id`. If one person has two IDs, their return is not seen.
