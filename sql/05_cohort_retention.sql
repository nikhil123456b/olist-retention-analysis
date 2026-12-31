-- =====================================================================================
-- Olist retention analysis - 05: monthly cohort retention
-- Dialect: DuckDB
-- Cohort       = month of a customer's first purchase
-- month_offset = whole months between the cohort month and a later purchase month
-- retention_pct= share of the cohort that purchased in that month (offset 0 is always 100)
-- Uses every customer in the analysis window. No eligibility cut-off is needed here:
-- months a cohort has not reached yet simply have no row.
-- Same-day orders are merged, so a second order on the first date is not a return.
-- =====================================================================================
WITH purchases AS (
    SELECT DISTINCT c.customer_unique_id,
           CAST(o.order_purchase_timestamp AS DATE) AS purchase_date
    FROM customers c
    JOIN orders o ON o.customer_id = c.customer_id
    WHERE o.order_status = 'delivered'
      AND o.order_purchase_timestamp >= TIMESTAMP '2017-01-01'
      AND o.order_purchase_timestamp <  TIMESTAMP '2018-09-01'
),
firsts AS (
    SELECT customer_unique_id,
           date_trunc('month', MIN(purchase_date)) AS cohort_month
    FROM purchases
    GROUP BY customer_unique_id
),
activity AS (
    SELECT p.customer_unique_id,
           f.cohort_month,
           date_diff('month', f.cohort_month, date_trunc('month', p.purchase_date)) AS month_offset
    FROM purchases p
    JOIN firsts f ON f.customer_unique_id = p.customer_unique_id
),
counts AS (
    SELECT cohort_month, month_offset, COUNT(DISTINCT customer_unique_id) AS customers
    FROM activity
    GROUP BY cohort_month, month_offset
)
SELECT cohort_month,
       month_offset,
       customers,
       ROUND(100.0 * customers
             / FIRST_VALUE(customers) OVER (PARTITION BY cohort_month ORDER BY month_offset), 2) AS retention_pct
FROM counts
ORDER BY cohort_month, month_offset;
