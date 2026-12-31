-- =====================================================================================
-- Olist retention analysis - 04: 180-day repeat rate by first-purchase factor
-- Dialect: DuckDB. Requires table first_order_features (sql/03_first_order_features.sql).
-- Every query returns customers and returners next to the rate, so small groups are visible.
-- Overall rate for reference: 1,112 / 56,194 = 1.98%.
-- =====================================================================================

-- 4.1 Delivery on time vs late            (on time 2.01%, late 1.66%)
SELECT is_late, COUNT(*) AS customers, SUM(returned_180) AS returners,
       ROUND(100.0 * AVG(returned_180), 2) AS repeat_rate_pct
FROM first_order_features
GROUP BY 1
ORDER BY 1;

-- 4.2 Review score                        (1 star 1.72% ... 5 stars 2.12%)
SELECT review_score, COUNT(*) AS customers, SUM(returned_180) AS returners,
       ROUND(100.0 * AVG(returned_180), 2) AS repeat_rate_pct
FROM first_order_features
GROUP BY 1
ORDER BY 1;

-- 4.3 Items in the first purchase         (1 item 1.87%, 2+ items 2.90%)
SELECT CASE WHEN n_items = 1 THEN '1 item' ELSE '2+ items' END AS items,
       COUNT(*) AS customers, SUM(returned_180) AS returners,
       ROUND(100.0 * AVG(returned_180), 2) AS repeat_rate_pct
FROM first_order_features
GROUP BY 1
ORDER BY 1;

-- 4.4 Orders placed on the first day      (1 order 1.94%, 2+ orders 5.15% on 679 customers)
SELECT CASE WHEN n_orders = 1 THEN '1 order' ELSE '2+ orders' END AS orders_on_first_day,
       COUNT(*) AS customers, SUM(returned_180) AS returners,
       ROUND(100.0 * AVG(returned_180), 2) AS repeat_rate_pct
FROM first_order_features
GROUP BY 1
ORDER BY 1;

-- 4.5 Product category, groups of 500+ customers   (1.04% cool_stuff to 3.13% fashion_bags_accessories)
SELECT main_category, COUNT(*) AS customers, SUM(returned_180) AS returners,
       ROUND(100.0 * AVG(returned_180), 2) AS repeat_rate_pct
FROM first_order_features
GROUP BY 1
HAVING COUNT(*) >= 500
ORDER BY repeat_rate_pct DESC;

-- 4.6 Payment type                        (voucher 2.62%, others about 1.9-2.0%)
SELECT payment_type, COUNT(*) AS customers, SUM(returned_180) AS returners,
       ROUND(100.0 * AVG(returned_180), 2) AS repeat_rate_pct
FROM first_order_features
GROUP BY 1
ORDER BY repeat_rate_pct DESC;

-- 4.7 Instalments, bucketed               (1: 1.95%, 2-6: 1.86%, 7+: 2.49%)
SELECT CASE WHEN max_installments = 1 THEN '1'
            WHEN max_installments <= 6 THEN '2-6'
            ELSE '7+' END AS installments,
       COUNT(*) AS customers, SUM(returned_180) AS returners,
       ROUND(100.0 * AVG(returned_180), 2) AS repeat_rate_pct
FROM first_order_features
GROUP BY 1
ORDER BY 1;

-- 4.8 Customer state, groups of 500+ customers     (SP 2.23% on 22,310 customers)
SELECT customer_state, COUNT(*) AS customers, SUM(returned_180) AS returners,
       ROUND(100.0 * AVG(returned_180), 2) AS repeat_rate_pct
FROM first_order_features
GROUP BY 1
HAVING COUNT(*) >= 500
ORDER BY repeat_rate_pct DESC;

-- 4.9 Order value in four equal-sized groups       (1.81% to 2.16%, no trend)
WITH q AS (
    SELECT returned_180, order_value,
           NTILE(4) OVER (ORDER BY order_value) AS value_quartile
    FROM first_order_features
    WHERE order_value IS NOT NULL
)
SELECT value_quartile,
       MIN(order_value) AS from_value,
       MAX(order_value) AS to_value,
       COUNT(*) AS customers, SUM(returned_180) AS returners,
       ROUND(100.0 * AVG(returned_180), 2) AS repeat_rate_pct
FROM q
GROUP BY 1
ORDER BY 1;
