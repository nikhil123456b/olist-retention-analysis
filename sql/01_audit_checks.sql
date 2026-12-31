-- =====================================================================================
-- Olist retention analysis - 01: data audit checks
-- Dialect: DuckDB
-- Tables: customers, orders, order_items, payments, reviews, products, sellers,
--         geolocation, category_translation
-- Each query proves one statement made in docs/01_data_audit.md.
-- Expected results are noted where they were confirmed on the Kaggle files.
-- =====================================================================================


-- -------------------------------------------------------------------------------------
-- SECTION 1 - Row counts
-- -------------------------------------------------------------------------------------

-- 1.1 Rows in every table
SELECT 'customers' AS table_name, COUNT(*) AS row_count FROM customers
UNION ALL SELECT 'orders', COUNT(*) FROM orders
UNION ALL SELECT 'order_items', COUNT(*) FROM order_items
UNION ALL SELECT 'payments', COUNT(*) FROM payments
UNION ALL SELECT 'reviews', COUNT(*) FROM reviews
UNION ALL SELECT 'products', COUNT(*) FROM products
UNION ALL SELECT 'sellers', COUNT(*) FROM sellers
UNION ALL SELECT 'geolocation', COUNT(*) FROM geolocation
UNION ALL SELECT 'category_translation', COUNT(*) FROM category_translation
ORDER BY row_count DESC;


-- -------------------------------------------------------------------------------------
-- SECTION 2 - Primary keys
-- A column (or set of columns) is a key when its distinct count equals the row count.
-- -------------------------------------------------------------------------------------

-- 2.1 customers: customer_id is the key (99,441 = 99,441); customer_unique_id is not (96,096)
SELECT COUNT(*) AS row_count,
       COUNT(DISTINCT customer_id) AS distinct_customer_id,
       COUNT(DISTINCT customer_unique_id) AS distinct_customer_unique_id
FROM customers;

-- 2.2 orders: order_id is the key (99,441). customer_id is also unique here (99,441),
--     which shows customer_id is issued once per order and cannot identify a returning person.
SELECT COUNT(*) AS row_count,
       COUNT(DISTINCT order_id) AS distinct_order_id,
       COUNT(DISTINCT customer_id) AS distinct_customer_id
FROM orders;

-- 2.3 products: product_id is the key (32,951)
SELECT COUNT(*) AS row_count, COUNT(DISTINCT product_id) AS distinct_product_id
FROM products;

-- 2.4 sellers: seller_id is the key (3,095)
SELECT COUNT(*) AS row_count, COUNT(DISTINCT seller_id) AS distinct_seller_id
FROM sellers;

-- 2.5 order_items: no single-column key. (order_id, order_item_id) is the key (112,650).
SELECT COUNT(*) AS row_count,
       COUNT(DISTINCT order_id) AS distinct_order_id,
       COUNT(DISTINCT order_item_id) AS distinct_order_item_id,
       (SELECT COUNT(*) FROM (SELECT DISTINCT order_id, order_item_id FROM order_items)) AS distinct_pair
FROM order_items;

-- 2.6 payments: (order_id, payment_sequential) is the key (103,886). 99,440 distinct orders.
SELECT COUNT(*) AS row_count,
       COUNT(DISTINCT order_id) AS distinct_order_id,
       (SELECT COUNT(*) FROM (SELECT DISTINCT order_id, payment_sequential FROM payments)) AS distinct_pair
FROM payments;

-- 2.7 reviews: review_id is NOT unique (98,410 of 99,224) and neither is order_id (98,673).
--     (review_id, order_id) together is the key (99,224).
SELECT COUNT(*) AS row_count,
       COUNT(DISTINCT review_id) AS distinct_review_id,
       COUNT(DISTINCT order_id) AS distinct_order_id,
       (SELECT COUNT(*) FROM (SELECT DISTINCT review_id, order_id FROM reviews)) AS distinct_pair
FROM reviews;

-- 2.8 category_translation: product_category_name should be the key
SELECT COUNT(*) AS row_count,
       COUNT(DISTINCT product_category_name) AS distinct_category
FROM category_translation;

-- 2.9 geolocation: no key. Even (lat, lng) repeats: 718,463 distinct pairs in 1,000,163 rows.
SELECT COUNT(*) AS row_count,
       COUNT(DISTINCT geolocation_zip_code_prefix) AS distinct_zip_prefix,
       (SELECT COUNT(*) FROM (SELECT DISTINCT geolocation_lat, geolocation_lng FROM geolocation)) AS distinct_lat_lng
FROM geolocation;


-- -------------------------------------------------------------------------------------
-- SECTION 3 - One-to-many relationships (join traps)
-- -------------------------------------------------------------------------------------

-- 3.1 How many orders have more than one payment row, item row, or review row
SELECT 'payments' AS child_table, COUNT(*) AS orders_with_multiple_rows
FROM (SELECT order_id FROM payments GROUP BY order_id HAVING COUNT(*) > 1)
UNION ALL
SELECT 'order_items', COUNT(*)
FROM (SELECT order_id FROM order_items GROUP BY order_id HAVING COUNT(*) > 1)
UNION ALL
SELECT 'reviews', COUNT(*)
FROM (SELECT order_id FROM reviews GROUP BY order_id HAVING COUNT(*) > 1);

-- 3.2 Example of a multi-payment order (typically a voucher plus a card)
SELECT *
FROM payments
WHERE order_id IN (SELECT order_id FROM payments GROUP BY order_id HAVING COUNT(*) > 1)
ORDER BY order_id, payment_sequential
LIMIT 10;

-- 3.3 geolocation: rows per zip prefix. The largest prefix (24220) has 1,146 rows.
SELECT geolocation_zip_code_prefix, COUNT(*) AS row_count
FROM geolocation
GROUP BY 1
ORDER BY row_count DESC
LIMIT 5;

-- 3.4 The trap: joining customers straight to geolocation returns 15,083,455 rows
--     from 99,441 customers (about 152 times too many).
SELECT COUNT(*) AS rows_after_join
FROM customers c
JOIN geolocation g
  ON CAST(c.customer_zip_code_prefix AS VARCHAR) = CAST(g.geolocation_zip_code_prefix AS VARCHAR);

-- 3.5 The safe pattern: one row per zip prefix first, then join. Must return 99,441 rows.
WITH geo AS (
    SELECT CAST(geolocation_zip_code_prefix AS VARCHAR) AS zip,
           AVG(geolocation_lat) AS lat,
           AVG(geolocation_lng) AS lng
    FROM geolocation
    GROUP BY 1
)
SELECT COUNT(*) AS rows_after_join,
       COUNT(g.zip) AS customers_with_location,
       COUNT(*) - COUNT(g.zip) AS customers_without_location
FROM customers c
LEFT JOIN geo g
  ON CAST(c.customer_zip_code_prefix AS VARCHAR) = g.zip;


-- -------------------------------------------------------------------------------------
-- SECTION 4 - Coverage gaps
-- -------------------------------------------------------------------------------------

-- 4.1 Orders with no payment row (1 order: bfbd0f9bdef84302105ad712db648a6c, delivered)
SELECT o.order_id, o.order_status, o.order_purchase_timestamp
FROM orders o
LEFT JOIN (SELECT DISTINCT order_id FROM payments) p ON p.order_id = o.order_id
WHERE p.order_id IS NULL;

-- 4.2 Orders with no item rows, by status (775 orders:
--     unavailable 603, canceled 164, created 5, invoiced 2, shipped 1)
SELECT o.order_status, COUNT(*) AS orders_without_items
FROM orders o
LEFT JOIN (SELECT DISTINCT order_id FROM order_items) i ON i.order_id = o.order_id
WHERE i.order_id IS NULL
GROUP BY 1
ORDER BY orders_without_items DESC;

-- 4.3 Orders with no review (99,441 orders - 98,673 reviewed = 768)
SELECT COUNT(*) AS orders_without_review
FROM orders o
LEFT JOIN (SELECT DISTINCT order_id FROM reviews) r ON r.order_id = o.order_id
WHERE r.order_id IS NULL;

-- 4.4 Order status distribution (input to the "what counts as a purchase" decision)
SELECT order_status,
       COUNT(*) AS orders,
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct_of_orders
FROM orders
GROUP BY 1
ORDER BY orders DESC;


-- -------------------------------------------------------------------------------------
-- SECTION 5 - Customers and repeat purchase (first headline number)
-- -------------------------------------------------------------------------------------

-- 5.1 Repeat customers, counted on customer_unique_id, all order statuses.
--     2,997 of 96,096 customers (3.12%) placed more than one order.
WITH orders_per_customer AS (
    SELECT c.customer_unique_id, COUNT(DISTINCT o.order_id) AS order_count
    FROM orders o
    JOIN customers c ON c.customer_id = o.customer_id
    GROUP BY 1
)
SELECT COUNT(*) AS customers,
       SUM(CASE WHEN order_count > 1 THEN 1 ELSE 0 END) AS repeat_customers,
       ROUND(100.0 * SUM(CASE WHEN order_count > 1 THEN 1 ELSE 0 END) / COUNT(*), 2) AS repeat_rate_pct
FROM orders_per_customer;

-- 5.2 The same question asked with the wrong ID. Returns zero repeat customers,
--     because customer_id is new for every order.
WITH orders_per_customer AS (
    SELECT customer_id, COUNT(DISTINCT order_id) AS order_count
    FROM orders
    GROUP BY 1
)
SELECT COUNT(*) AS customer_ids,
       SUM(CASE WHEN order_count > 1 THEN 1 ELSE 0 END) AS repeat_customers
FROM orders_per_customer;


-- -------------------------------------------------------------------------------------
-- SECTION 6 - Time coverage
-- -------------------------------------------------------------------------------------

-- 6.1 First and last purchase timestamp
SELECT MIN(order_purchase_timestamp) AS first_order,
       MAX(order_purchase_timestamp) AS last_order
FROM orders;

-- 6.2 Orders per month. The edge months are near-empty, so the analysis window is
--     January 2017 to August 2018.
SELECT date_trunc('month', order_purchase_timestamp) AS order_month,
       COUNT(*) AS total_orders
FROM orders
GROUP BY 1
ORDER BY 1;

-- 6.3 Orders inside and outside the analysis window
SELECT CASE WHEN order_purchase_timestamp >= TIMESTAMP '2017-01-01'
             AND order_purchase_timestamp <  TIMESTAMP '2018-09-01'
            THEN 'inside window (2017-01 to 2018-08)'
            ELSE 'outside window' END AS period,
       COUNT(*) AS orders
FROM orders
GROUP BY 1;
