-- =====================================================================================
-- Olist retention analysis - 06: inputs for the experiment design
-- Dialect: DuckDB. Requires first_purchase and first_order_features (sql/03).
-- =====================================================================================

-- 6.1 Value of a returner's second purchase.
--     Result: 1,112 returners, average 149.98, median 108.43, total 166,782.63 (reais).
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
second_dates AS (                       -- second purchase date of customers who returned within 180 days
    SELECT r.customer_unique_id, r.purchase_date AS second_date
    FROM ranked r
    JOIN first_purchase fp ON fp.customer_unique_id = r.customer_unique_id
    WHERE r.order_number = 2
      AND fp.returned_180 = 1
),
items_agg AS (                          -- one row per order
    SELECT order_id, SUM(price + freight_value) AS order_value
    FROM order_items
    GROUP BY order_id
),
second_value AS (                       -- everything bought on the second date
    SELECT s.customer_unique_id, SUM(i.order_value) AS second_purchase_value
    FROM second_dates s
    JOIN customers c ON c.customer_unique_id = s.customer_unique_id
    JOIN orders o ON o.customer_id = c.customer_id
    JOIN items_agg i ON i.order_id = o.order_id
    WHERE CAST(o.order_purchase_timestamp AS DATE) = s.second_date
      AND o.order_status = 'delivered'
    GROUP BY s.customer_unique_id
)
SELECT COUNT(*) AS returners,
       ROUND(AVG(second_purchase_value), 2) AS avg_second_purchase_value,
       ROUND(quantile_cont(second_purchase_value, 0.5), 2) AS median_second_purchase_value,
       ROUND(SUM(second_purchase_value), 2) AS total_second_purchase_value
FROM second_value;

-- 6.2 Baseline for the primary metric and a guardrail: share of first purchases with 2+ items
--     (6,132 of 56,194 = 10.91%) and the average first-order value of each group.
SELECT CASE WHEN n_items = 1 THEN '1 item' ELSE '2+ items' END AS first_basket,
       COUNT(*) AS customers,
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct_of_customers,
       ROUND(AVG(order_value), 2) AS avg_first_order_value,
       ROUND(quantile_cont(order_value, 0.5), 2) AS median_first_order_value
FROM first_order_features
GROUP BY 1
ORDER BY 1;

-- 6.3 New customers per month (cohort sizes), used to estimate enrolment time.
--     2018 cohorts average 6,403 a month (44,824 over January to July 2018).
WITH firsts AS (
    SELECT c.customer_unique_id,
           date_trunc('month', MIN(CAST(o.order_purchase_timestamp AS DATE))) AS cohort_month
    FROM customers c
    JOIN orders o ON o.customer_id = c.customer_id
    WHERE o.order_status = 'delivered'
      AND o.order_purchase_timestamp >= TIMESTAMP '2017-01-01'
      AND o.order_purchase_timestamp <  TIMESTAMP '2018-09-01'
    GROUP BY 1
)
SELECT cohort_month, COUNT(*) AS new_customers
FROM firsts
GROUP BY 1
ORDER BY 1;
