-- =====================================================================================
-- Olist retention analysis - 03: first purchase table and first-order features
-- Dialect: DuckDB
-- Builds two tables used by every later analysis:
--   first_purchase        one row per eligible customer: first date, returned within 180 days
--   first_order_features  the same customers, with details of their first purchase
-- Definitions are in docs/02_metric_definitions.md.
-- =====================================================================================


-- -------------------------------------------------------------------------------------
-- TABLE 1 - first_purchase
-- Purchase   = delivered order between 2017-01-01 and 2018-08-31
-- Occasion   = one row per customer per calendar date (same-day orders merged)
-- Eligible   = first purchase on or before 2018-03-04 (a full 180 days inside the data)
-- Expected   : 56,194 rows, 1,112 with returned_180 = 1
-- -------------------------------------------------------------------------------------
CREATE OR REPLACE TABLE first_purchase AS
WITH purchases AS (
    SELECT DISTINCT c.customer_unique_id,
           CAST(o.order_purchase_timestamp AS DATE) AS purchase_date
    FROM customers c
    JOIN orders o ON o.customer_id = c.customer_id
    WHERE o.order_status = 'delivered'
      AND o.order_purchase_timestamp >= TIMESTAMP '2017-01-01'
      AND o.order_purchase_timestamp <  TIMESTAMP '2018-09-01'
),
ranked AS (
    SELECT *,
           ROW_NUMBER() OVER (PARTITION BY customer_unique_id ORDER BY purchase_date) AS order_number
    FROM purchases
),
gaps AS (
    SELECT customer_unique_id,
           MIN(CASE WHEN order_number = 1 THEN purchase_date END) AS first_date,
           date_diff('day',
                     MIN(CASE WHEN order_number = 1 THEN purchase_date END),
                     MIN(CASE WHEN order_number = 2 THEN purchase_date END)) AS days_to_second
    FROM ranked
    GROUP BY customer_unique_id
)
SELECT customer_unique_id,
       first_date,
       -- one-time buyers have NULL days_to_second and must come out as 0, not NULL
       CASE WHEN days_to_second IS NOT NULL AND days_to_second <= 180 THEN 1 ELSE 0 END AS returned_180
FROM gaps
WHERE first_date <= DATE '2018-03-04';

-- Check 1.1: must return 56,194 customers and 1,112 returners
SELECT COUNT(*) AS customers, SUM(returned_180) AS returners
FROM first_purchase;


-- -------------------------------------------------------------------------------------
-- TABLE 2 - first_order_features
-- Every feature describes the FIRST purchase only (orders on first_date, delivered).
-- Filtering to the first date matters: without it, a returner's later orders would leak
-- into features that are meant to describe the first purchase.
-- Child tables are aggregated to one row per order before joining, so nothing is
-- double-counted (see docs/01_data_audit.md, join traps).
-- Expected: 56,194 rows, 1,112 returners.
-- -------------------------------------------------------------------------------------
CREATE OR REPLACE TABLE first_order_features AS
WITH first_orders AS (                  -- the order(s) behind each first purchase
    SELECT fp.customer_unique_id,
           fp.first_date,
           fp.returned_180,
           o.order_id,
           c.customer_state,
           date_diff('day', o.order_purchase_timestamp, o.order_delivered_customer_date) AS delivery_days,
           CASE WHEN o.order_delivered_customer_date > o.order_estimated_delivery_date
                THEN 1 ELSE 0 END AS is_late
    FROM first_purchase fp
    JOIN customers c ON c.customer_unique_id = fp.customer_unique_id
    JOIN orders o ON o.customer_id = c.customer_id
    WHERE CAST(o.order_purchase_timestamp AS DATE) = fp.first_date
      AND o.order_status = 'delivered'
),
items_agg AS (                          -- one row per order
    SELECT order_id,
           SUM(price + freight_value) AS order_value,
           COUNT(*) AS n_items
    FROM order_items
    GROUP BY order_id
),
reviews_agg AS (                        -- one row per order, lowest score = worst experience
    SELECT order_id, MIN(review_score) AS review_score
    FROM reviews
    GROUP BY order_id
),
order_level AS (                        -- back to one row per customer
    SELECT fo.customer_unique_id,
           COUNT(DISTINCT fo.order_id) AS n_orders,
           MAX(fo.delivery_days) AS delivery_days,
           MAX(fo.is_late) AS is_late,
           MIN(r.review_score) AS review_score,
           SUM(i.order_value) AS order_value,
           SUM(i.n_items) AS n_items
    FROM first_orders fo
    LEFT JOIN items_agg i ON i.order_id = fo.order_id
    LEFT JOIN reviews_agg r ON r.order_id = fo.order_id
    GROUP BY fo.customer_unique_id
),
payments_ranked AS (                    -- highest-value payment on the first purchase
    SELECT fo.customer_unique_id,
           fo.customer_state,
           p.payment_type,
           p.payment_installments,
           ROW_NUMBER() OVER (PARTITION BY fo.customer_unique_id
                              ORDER BY p.payment_value DESC, fo.order_id, p.payment_sequential) AS rn
    FROM first_orders fo
    JOIN payments p ON p.order_id = fo.order_id
),
payments_agg AS (
    SELECT customer_unique_id, MAX(payment_installments) AS max_installments
    FROM payments_ranked
    GROUP BY customer_unique_id
),
state_pick AS (                         -- two customers have two states on the first date
    SELECT customer_unique_id, MIN(customer_state) AS customer_state
    FROM first_orders
    GROUP BY customer_unique_id
),
items_ranked AS (                       -- category of the most expensive item
    SELECT fo.customer_unique_id,
           COALESCE(ct.product_category_name_english, pr.product_category_name, 'unknown') AS main_category,
           ROW_NUMBER() OVER (PARTITION BY fo.customer_unique_id
                              ORDER BY oi.price DESC, oi.order_id, oi.order_item_id) AS rn
    FROM first_orders fo
    JOIN order_items oi ON oi.order_id = fo.order_id
    LEFT JOIN products pr ON pr.product_id = oi.product_id
    LEFT JOIN category_translation ct ON ct.product_category_name = pr.product_category_name
)
SELECT fp.customer_unique_id,
       fp.first_date,
       fp.returned_180,
       ol.n_orders,
       ol.n_items,
       ol.order_value,
       ol.delivery_days,
       ol.is_late,
       ol.review_score,
       pk.payment_type,
       pa.max_installments,
       COALESCE(pk.customer_state, sp.customer_state) AS customer_state,
       ir.main_category
FROM first_purchase fp
LEFT JOIN order_level ol     ON ol.customer_unique_id = fp.customer_unique_id
LEFT JOIN payments_ranked pk ON pk.customer_unique_id = fp.customer_unique_id AND pk.rn = 1
LEFT JOIN payments_agg pa    ON pa.customer_unique_id = fp.customer_unique_id
LEFT JOIN state_pick sp      ON sp.customer_unique_id = fp.customer_unique_id
LEFT JOIN items_ranked ir    ON ir.customer_unique_id = fp.customer_unique_id AND ir.rn = 1;

-- Check 2.1: must return 56,194 customers and 1,112 returners, with no duplicate customers
SELECT COUNT(*) AS customers,
       COUNT(DISTINCT customer_unique_id) AS distinct_customers,
       SUM(returned_180) AS returners
FROM first_order_features;

-- Check 2.2: missing values per feature
SELECT SUM(CASE WHEN review_score  IS NULL THEN 1 ELSE 0 END) AS null_review_score,
       SUM(CASE WHEN delivery_days IS NULL THEN 1 ELSE 0 END) AS null_delivery_days,
       SUM(CASE WHEN payment_type  IS NULL THEN 1 ELSE 0 END) AS null_payment_type,
       SUM(CASE WHEN order_value   IS NULL THEN 1 ELSE 0 END) AS null_order_value,
       SUM(CASE WHEN main_category IS NULL OR main_category = 'unknown' THEN 1 ELSE 0 END) AS unknown_category
FROM first_order_features;
