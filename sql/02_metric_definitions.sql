-- =====================================================================================
-- Olist retention analysis - 02: metric definitions
-- Dialect: DuckDB
-- Each query supports one decision in docs/02_metric_definitions.md.
-- Analysis window: 2017-01-01 to 2018-08-31. Customer = customer_unique_id.
-- =====================================================================================


-- -------------------------------------------------------------------------------------
-- DECISION 1 - What counts as a purchase
-- -------------------------------------------------------------------------------------

-- 1.1 Order status distribution. Delivered orders are the purchase definition.
SELECT order_status,
       COUNT(*) AS orders,
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct_of_orders
FROM orders
GROUP BY 1
ORDER BY orders DESC;


-- -------------------------------------------------------------------------------------
-- DECISION 2 - Same-day orders are one purchase occasion
-- -------------------------------------------------------------------------------------

-- 2.1 Days from first to second order, counting every delivered order separately.
--     2,789 customers have a second order; 29.7% of those are on the same calendar date.
WITH purchases AS (
    SELECT c.customer_unique_id, o.order_id, o.order_purchase_timestamp
    FROM customers c
    JOIN orders o ON c.customer_id = o.customer_id
    WHERE o.order_status = 'delivered'
      AND o.order_purchase_timestamp >= TIMESTAMP '2017-01-01'
      AND o.order_purchase_timestamp <  TIMESTAMP '2018-09-01'
),
ranked AS (
    SELECT *,
           ROW_NUMBER() OVER (PARTITION BY customer_unique_id
                              ORDER BY order_purchase_timestamp) AS order_number
    FROM purchases
),
gaps AS (
    SELECT customer_unique_id,
           date_diff('day',
                     MIN(CASE WHEN order_number = 1 THEN order_purchase_timestamp END),
                     MIN(CASE WHEN order_number = 2 THEN order_purchase_timestamp END)) AS days_to_second
    FROM ranked
    GROUP BY customer_unique_id
)
SELECT COUNT(*) AS customers_with_second_order,
       SUM(CASE WHEN days_to_second = 0 THEN 1 ELSE 0 END) AS same_day,
       ROUND(100.0 * SUM(CASE WHEN days_to_second = 0 THEN 1 ELSE 0 END) / COUNT(*), 1) AS same_day_pct
FROM gaps
WHERE days_to_second IS NOT NULL;

-- 2.2 Evidence: the actual orders behind same-day "repeats". Many pairs are seconds apart,
--     which shows one shopping trip recorded as two orders.
WITH purchases AS (
    SELECT c.customer_unique_id, o.order_id, o.order_purchase_timestamp
    FROM customers c
    JOIN orders o ON c.customer_id = o.customer_id
    WHERE o.order_status = 'delivered'
      AND o.order_purchase_timestamp >= TIMESTAMP '2017-01-01'
      AND o.order_purchase_timestamp <  TIMESTAMP '2018-09-01'
),
same_day_customers AS (
    SELECT customer_unique_id
    FROM purchases
    GROUP BY customer_unique_id, CAST(order_purchase_timestamp AS DATE)
    HAVING COUNT(*) > 1
)
SELECT p.customer_unique_id, p.order_id, p.order_purchase_timestamp
FROM purchases p
JOIN (SELECT DISTINCT customer_unique_id FROM same_day_customers) s
  ON s.customer_unique_id = p.customer_unique_id
ORDER BY p.customer_unique_id, p.order_purchase_timestamp
LIMIT 40;


-- -------------------------------------------------------------------------------------
-- DECISION 3 - Return window
-- -------------------------------------------------------------------------------------

-- 3.1 Days from first to second purchase OCCASION (one row per customer per date).
--     2,005 real repeat customers. Median 74, p75 174, p90 284.
--     Captured within 90 / 180 / 365 days: 55.1% / 76.2% / 96.1%.
WITH purchases AS (
    SELECT DISTINCT c.customer_unique_id,
           CAST(o.order_purchase_timestamp AS DATE) AS purchase_date
    FROM customers c
    JOIN orders o ON c.customer_id = o.customer_id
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
           date_diff('day',
                     MIN(CASE WHEN order_number = 1 THEN purchase_date END),
                     MIN(CASE WHEN order_number = 2 THEN purchase_date END)) AS days_to_second
    FROM ranked
    GROUP BY customer_unique_id
)
SELECT COUNT(*) AS real_repeat_customers,
       quantile_cont(days_to_second, 0.50) AS median,
       quantile_cont(days_to_second, 0.75) AS p75,
       quantile_cont(days_to_second, 0.90) AS p90,
       ROUND(100.0 * AVG(CASE WHEN days_to_second <= 90  THEN 1 ELSE 0 END), 1) AS pct_within_90,
       ROUND(100.0 * AVG(CASE WHEN days_to_second <= 180 THEN 1 ELSE 0 END), 1) AS pct_within_180,
       ROUND(100.0 * AVG(CASE WHEN days_to_second <= 365 THEN 1 ELSE 0 END), 1) AS pct_within_365
FROM gaps
WHERE days_to_second IS NOT NULL;


-- -------------------------------------------------------------------------------------
-- DECISION 4 - Eligibility and the repeat rate under each window
-- -------------------------------------------------------------------------------------

-- 4.1 Eligible customers, returners and repeat rate for 90, 180 and 365 days.
--     A customer is eligible for a window only if the whole window fits before 2018-08-31.
--     Results: 90d 981 / 75,448 = 1.30%; 180d 1,112 / 56,194 = 1.98%; 365d 713 / 21,404 = 3.33%.
WITH purchases AS (
    SELECT DISTINCT c.customer_unique_id,
           CAST(o.order_purchase_timestamp AS DATE) AS purchase_date
    FROM customers c
    JOIN orders o ON c.customer_id = o.customer_id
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
),
windows AS (
    SELECT 90 AS window_days UNION ALL SELECT 180 UNION ALL SELECT 365
)
SELECT w.window_days,
       SUM(CASE WHEN g.first_date <= DATE '2018-08-31' - w.window_days THEN 1 ELSE 0 END) AS eligible,
       SUM(CASE WHEN g.first_date <= DATE '2018-08-31' - w.window_days
                 AND g.days_to_second <= w.window_days THEN 1 ELSE 0 END) AS returned,
       ROUND(100.0 * SUM(CASE WHEN g.first_date <= DATE '2018-08-31' - w.window_days
                               AND g.days_to_second <= w.window_days THEN 1 ELSE 0 END)
                   / SUM(CASE WHEN g.first_date <= DATE '2018-08-31' - w.window_days THEN 1 ELSE 0 END), 2)
           AS repeat_rate_pct
FROM gaps g
CROSS JOIN windows w
GROUP BY w.window_days
ORDER BY w.window_days;
