# 01. Data audit

Before any analysis I checked what each table contains, what identifies a row, and where joins can go wrong.
Every statement here is backed by a query in [`sql/01_audit_checks.sql`](../sql/01_audit_checks.sql).

Source: Brazilian E-Commerce Public Dataset by Olist (Kaggle), 9 CSV files, loaded into DuckDB.

## 1. Tables

| Table | Rows | One row is | Key | Proof |
|---|---|---|---|---|
| `customers` | 99,441 | One customer record attached to one order | `customer_id` | 99,441 distinct |
| `orders` | 99,441 | One order | `order_id` | 99,441 distinct |
| `order_items` | 112,650 | One item line within an order | `(order_id, order_item_id)` | 112,650 distinct pairs |
| `payments` | 103,886 | One payment instalment or method within an order | `(order_id, payment_sequential)` | 103,886 distinct pairs |
| `reviews` | 99,224 | One review linked to one order | `(review_id, order_id)` | 99,224 distinct pairs |
| `products` | 32,951 | One product | `product_id` | 32,951 distinct |
| `sellers` | 3,095 | One seller | `seller_id` | 3,095 distinct |
| `geolocation` | 1,000,163 | One latitude/longitude point for a zip prefix | None | See section 2 |
| `category_translation` | 71 | One Portuguese category name with its English name | `product_category_name` | 71 distinct |

## 2. Join traps

Four tables have many rows per order or per zip prefix. Joining to them without aggregating first multiplies rows,
and SQL gives no warning.

| Join | What I found | Risk |
|---|---|---|
| `orders` to `payments` | 103,886 payment rows for 99,440 orders. Orders paid with more than one method (for example a voucher plus a card) have rows numbered 1, 2, 3 in `payment_sequential` | Summing anything from `orders` after this join double-counts those orders |
| `orders` to `order_items` | 112,650 item rows for 98,666 orders | Order-level values repeat once per item |
| `orders` to `reviews` | 99,224 review rows for 98,673 orders, and only 98,410 distinct `review_id` values. Some orders have more than one review, and some reviews are attached to more than one order | Average review score per order needs one review per order first |
| `customers` to `geolocation` | 19,015 zip prefixes across 1,000,163 rows. The largest prefix (24220) has 1,146 rows. A direct join of 99,441 customers returned **15,083,455 rows**, about 152 times too many | Any count or sum after this join is inflated by roughly 150 times |

**Rules I follow from here on:**
- Aggregate a child table to one row per order (or per zip prefix) before joining it.
- Never join `order_items` and `payments` to `orders` in the same query and then sum.
- Check the row count before and after every join.
- `geolocation` is left out unless a distance analysis needs it. If used, it is first reduced to one row per zip prefix
  (average latitude and longitude).

## 3. The customer ID issue

The `customers` table has two IDs and they mean different things.

| Column | Distinct values | Meaning |
|---|---|---|
| `customer_id` | 99,441 | Issued new for every order. It identifies the customer record on one order, not a person |
| `customer_unique_id` | 96,096 | The stable ID of the person |

Evidence: `orders` has 99,441 orders and 99,441 distinct `customer_id` values, so a `customer_id` never appears on two orders.

**Decision:** all customer-level analysis (repeat purchase, retention, churn) uses `customer_unique_id`, reached by
joining `orders` to `customers` on `customer_id`.

What goes wrong otherwise: counting repeat buyers on `customer_id` returns zero, because every `customer_id` has
exactly one order.

**First headline number:** 2,997 of 96,096 customers (3.12%) placed more than one order. About 97% bought once.
This counts every order status and the full date range, so it will change slightly once the purchase definition
and analysis window below are applied.

## 4. Gaps

| Gap | Size | Detail | Treatment |
|---|---|---|---|
| Order with no payment row | 1 order | `bfbd0f9bdef84302105ad712db648a6c`, status delivered | Noted. One row, no effect on results |
| Orders with no item rows | 775 orders | unavailable 603, canceled 164, created 5, invoiced 2, shipped 1 | These never became a sale. They carry no revenue and are excluded from revenue figures |
| Orders with no review | 768 orders | 99,441 orders minus 98,673 with a review | Excluded from review-score analysis only |

## 5. Analysis window

Orders by purchase month show near-empty months at both ends of the data:

- September 2016 and December 2016 together have 5 orders. October 2016 has 324 and November 2016 has none.
- September 2018 and October 2018 together have 20 orders.

**Decision:** the analysis window is January 2017 to August 2018, 20 full months. Orders outside it are excluded
from trends and retention.

**Consequence for retention:** the data ends in August 2018, so customers who first bought late in the window had
little time to return before the data stops (right-censoring). A simple "ever came back" rate understates retention
for recent customers. Retention will be measured over a fixed period after the first purchase, using only customers
who had that full period available.

## 6. Open questions

1. **Which order statuses count as a purchase?** Options: delivered only, or everything except canceled and
   unavailable. To be decided in the metric definitions, using the status distribution (query 4.4).
2. **What does "churned" mean** on a marketplace with no subscription? To be defined and justified in Phase 2.
3. **Product categories:** do all category names in `products` have an English translation, and how many products
   have no category? Not yet checked.
4. **Geolocation:** how many customers have a zip prefix with no match (query 3.5)? Only relevant if distance is used.
