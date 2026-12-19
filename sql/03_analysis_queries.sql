-- =====================================================================
-- File 3 of 3: Analytical queries (22 queries) - MySQL 8.0+
-- Each query starts with a header line:  -- Q<number>: <title> | <SQL concepts used>
-- =====================================================================
USE financial_analytics;

-- Q1: Top 10 largest sales lines | SELECT, JOIN, ORDER BY, LIMIT
SELECT f.row_id, f.order_id, p.product_name, f.sales, f.quantity, f.discount, ROUND(f.net_profit, 2) AS net_profit
FROM fact_sales f
JOIN dim_product p ON p.product_key = f.product_key
ORDER BY f.sales DESC
LIMIT 10;

-- Q2: Ten worst loss-making lines with discount of 50% or more | WHERE, JOIN, ORDER BY
SELECT f.row_id, f.order_id, p.product_name, f.discount, ROUND(f.sales, 2) AS sales, ROUND(f.net_profit, 2) AS net_profit
FROM fact_sales f
JOIN dim_product p ON p.product_key = f.product_key
WHERE f.discount >= 0.5 AND f.net_profit < 0
ORDER BY f.net_profit ASC
LIMIT 10;

-- Q3: Headline KPIs | Aggregate functions
SELECT ROUND(SUM(sales), 2)                                   AS total_revenue,
       ROUND(SUM(cost) + SUM(shipping_cost), 2)               AS total_expenses,
       ROUND(SUM(profit), 2)                                  AS gross_profit,
       ROUND(SUM(net_profit), 2)                              AS net_profit,
       ROUND(100.0 * SUM(profit) / SUM(sales), 2)             AS gross_margin_pct,
       ROUND(100.0 * SUM(net_profit) / SUM(sales), 2)         AS net_margin_pct,
       COUNT(DISTINCT order_id)                               AS orders,
       ROUND(SUM(sales) / COUNT(DISTINCT order_id), 2)        AS avg_order_value,
       ROUND(100.0 * SUM(cost) / SUM(sales), 2)               AS cost_to_revenue_pct,
       ROUND(100.0 * SUM(CASE WHEN net_profit < 0 THEN 1 ELSE 0 END) / COUNT(*), 2) AS loss_lines_pct
FROM fact_sales;

-- Q4: Yearly revenue, net profit and growth rate | CTE, GROUP BY, window function LAG
WITH yearly AS (
    SELECT d.year_num AS yr, SUM(f.sales) AS revenue, SUM(f.net_profit) AS net_profit
    FROM fact_sales f
    JOIN dim_date d ON d.date_key = f.order_date
    GROUP BY d.year_num
)
SELECT yr, ROUND(revenue, 2) AS revenue, ROUND(net_profit, 2) AS net_profit,
       ROUND(100.0 * net_profit / revenue, 2) AS net_margin_pct,
       ROUND(100.0 * (revenue - LAG(revenue) OVER (ORDER BY yr)) / LAG(revenue) OVER (ORDER BY yr), 2) AS revenue_growth_pct
FROM yearly
ORDER BY yr;

-- Q5: Monthly revenue with month-over-month growth | CTE, GROUP BY, LAG
WITH monthly AS (
    SELECT d.month_label AS month_label, SUM(f.sales) AS revenue, SUM(f.net_profit) AS net_profit
    FROM fact_sales f
    JOIN dim_date d ON d.date_key = f.order_date
    GROUP BY d.month_label
)
SELECT month_label, ROUND(revenue, 2) AS revenue, ROUND(net_profit, 2) AS net_profit,
       ROUND(100.0 * (revenue - LAG(revenue) OVER (ORDER BY month_label)) / LAG(revenue) OVER (ORDER BY month_label), 2) AS mom_growth_pct
FROM monthly
ORDER BY month_label;

-- Q6: Quarterly revenue and net profit | JOIN, GROUP BY on two columns
SELECT d.year_num, d.quarter_num, ROUND(SUM(f.sales), 2) AS revenue, ROUND(SUM(f.net_profit), 2) AS net_profit,
       ROUND(100.0 * SUM(f.net_profit) / SUM(f.sales), 2) AS net_margin_pct
FROM fact_sales f
JOIN dim_date d ON d.date_key = f.order_date
GROUP BY d.year_num, d.quarter_num
ORDER BY d.year_num, d.quarter_num;

-- Q7: Category and sub-category performance | JOIN, GROUP BY, ORDER BY
SELECT p.category, p.sub_category, ROUND(SUM(f.sales), 2) AS revenue, ROUND(SUM(f.net_profit), 2) AS net_profit,
       ROUND(100.0 * SUM(f.net_profit) / SUM(f.sales), 2) AS net_margin_pct
FROM fact_sales f
JOIN dim_product p ON p.product_key = f.product_key
GROUP BY p.category, p.sub_category
ORDER BY net_profit DESC;

-- Q8: Loss-making sub-categories | GROUP BY, HAVING
SELECT p.category, p.sub_category, ROUND(SUM(f.sales), 2) AS revenue, ROUND(SUM(f.net_profit), 2) AS net_profit
FROM fact_sales f
JOIN dim_product p ON p.product_key = f.product_key
GROUP BY p.category, p.sub_category
HAVING SUM(f.net_profit) < 0
ORDER BY net_profit ASC;

-- Q9: Regions with a net loss | JOIN, GROUP BY, HAVING
SELECT l.region, ROUND(SUM(f.sales), 2) AS revenue, ROUND(SUM(f.net_profit), 2) AS net_profit,
       ROUND(100.0 * SUM(f.net_profit) / SUM(f.sales), 2) AS net_margin_pct
FROM fact_sales f
JOIN dim_location l ON l.location_key = f.location_key
GROUP BY l.region
HAVING SUM(f.net_profit) < 0
ORDER BY net_profit ASC;

-- Q10: Markets ranked by net margin with share of sales | JOIN, GROUP BY, window function RANK
SELECT l.market, ROUND(SUM(f.sales), 2) AS revenue,
       ROUND(100.0 * SUM(f.sales) / (SELECT SUM(sales) FROM fact_sales), 1) AS sales_share_pct,
       ROUND(SUM(f.net_profit), 2) AS net_profit,
       ROUND(100.0 * SUM(f.net_profit) / SUM(f.sales), 2) AS net_margin_pct,
       RANK() OVER (ORDER BY SUM(f.net_profit) / SUM(f.sales) DESC) AS margin_rank
FROM fact_sales f
JOIN dim_location l ON l.location_key = f.location_key
GROUP BY l.market
ORDER BY margin_rank;

-- Q11: Discount level vs profitability | CASE, GROUP BY, AVG
SELECT CASE WHEN f.discount = 0 THEN '0%'
            WHEN f.discount <= 0.1 THEN '1-10%'
            WHEN f.discount <= 0.2 THEN '11-20%'
            WHEN f.discount <= 0.3 THEN '21-30%'
            WHEN f.discount <= 0.5 THEN '31-50%'
            ELSE '51%+' END AS discount_band,
       COUNT(*) AS order_lines,
       ROUND(AVG(f.net_profit), 2) AS avg_net_profit,
       ROUND(SUM(f.net_profit), 2) AS total_net_profit
FROM fact_sales f
GROUP BY discount_band
ORDER BY MIN(f.discount);

-- Q12: Shipping cost as a percentage of sales by ship mode | GROUP BY, ORDER BY
SELECT ship_mode, ROUND(SUM(sales), 2) AS revenue, ROUND(SUM(shipping_cost), 2) AS shipping_cost,
       ROUND(100.0 * SUM(shipping_cost) / SUM(sales), 2) AS shipping_pct_of_sales
FROM fact_sales
GROUP BY ship_mode
ORDER BY shipping_pct_of_sales DESC;

-- Q13: Customer segment performance | JOIN, GROUP BY
SELECT c.segment, COUNT(DISTINCT f.customer_id) AS customers, ROUND(SUM(f.sales), 2) AS revenue,
       ROUND(SUM(f.net_profit), 2) AS net_profit, ROUND(100.0 * SUM(f.net_profit) / SUM(f.sales), 2) AS net_margin_pct
FROM fact_sales f
JOIN dim_customer c ON c.customer_id = f.customer_id
GROUP BY c.segment
ORDER BY revenue DESC;

-- Q14: Top 10 customers by revenue | JOIN, GROUP BY, ORDER BY, LIMIT
SELECT c.customer_id, c.customer_name, c.segment, ROUND(SUM(f.sales), 2) AS revenue, ROUND(SUM(f.net_profit), 2) AS net_profit
FROM fact_sales f
JOIN dim_customer c ON c.customer_id = f.customer_id
GROUP BY c.customer_id, c.customer_name, c.segment
ORDER BY revenue DESC
LIMIT 10;

-- Q15: Top 10 products by net profit | JOIN, GROUP BY, ORDER BY, LIMIT
SELECT p.product_name, ROUND(SUM(f.sales), 2) AS revenue, ROUND(SUM(f.net_profit), 2) AS net_profit
FROM fact_sales f
JOIN dim_product p ON p.product_key = f.product_key
GROUP BY p.product_name
ORDER BY net_profit DESC
LIMIT 10;

-- Q16: Bottom 10 products by net profit | JOIN, GROUP BY, ORDER BY, LIMIT
SELECT p.product_name, ROUND(SUM(f.sales), 2) AS revenue, ROUND(SUM(f.net_profit), 2) AS net_profit
FROM fact_sales f
JOIN dim_product p ON p.product_key = f.product_key
GROUP BY p.product_name
ORDER BY net_profit ASC
LIMIT 10;

-- Q17: Sub-categories with a margin below the company average | Subquery in HAVING
SELECT p.sub_category, ROUND(100.0 * SUM(f.net_profit) / SUM(f.sales), 2) AS net_margin_pct, ROUND(SUM(f.sales), 2) AS revenue
FROM fact_sales f
JOIN dim_product p ON p.product_key = f.product_key
GROUP BY p.sub_category
HAVING SUM(f.net_profit) / SUM(f.sales) < (SELECT SUM(net_profit) / SUM(sales) FROM fact_sales)
ORDER BY net_margin_pct ASC;

-- Q18: Customers with revenue above the average customer (count and revenue share) | Nested subqueries, HAVING
SELECT COUNT(*) AS customers_above_average,
       ROUND(SUM(revenue), 2) AS revenue_from_them,
       ROUND(100.0 * SUM(revenue) / (SELECT SUM(sales) FROM fact_sales), 1) AS share_of_total_revenue_pct
FROM (
    SELECT customer_id, SUM(sales) AS revenue
    FROM fact_sales
    GROUP BY customer_id
    HAVING SUM(sales) > (SELECT AVG(cust_revenue) FROM (SELECT SUM(sales) AS cust_revenue FROM fact_sales GROUP BY customer_id) AS t)
) AS above_avg;

-- Q19: Rank sub-categories inside each category by net profit | CTE, window function RANK with PARTITION BY
WITH sub AS (
    SELECT p.category, p.sub_category, SUM(f.net_profit) AS net_profit
    FROM fact_sales f
    JOIN dim_product p ON p.product_key = f.product_key
    GROUP BY p.category, p.sub_category
)
SELECT category, sub_category, ROUND(net_profit, 2) AS net_profit,
       RANK() OVER (PARTITION BY category ORDER BY net_profit DESC) AS rank_in_category
FROM sub
ORDER BY category, rank_in_category;

-- Q20: Cumulative revenue within each year | CTE, window function SUM OVER
WITH monthly AS (
    SELECT d.year_num AS yr, d.month_num AS mn, SUM(f.sales) AS revenue
    FROM fact_sales f
    JOIN dim_date d ON d.date_key = f.order_date
    GROUP BY d.year_num, d.month_num
)
SELECT yr, mn, ROUND(revenue, 2) AS revenue,
       ROUND(SUM(revenue) OVER (PARTITION BY yr ORDER BY mn ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW), 2) AS cumulative_revenue
FROM monthly
ORDER BY yr, mn;

-- Q21: Most profitable product in each category | CTE, window function ROW_NUMBER
WITH prod AS (
    SELECT p.category, p.product_name, SUM(f.net_profit) AS net_profit,
           ROW_NUMBER() OVER (PARTITION BY p.category ORDER BY SUM(f.net_profit) DESC) AS rn
    FROM fact_sales f
    JOIN dim_product p ON p.product_key = f.product_key
    GROUP BY p.category, p.product_name
)
SELECT category, product_name, ROUND(net_profit, 2) AS net_profit
FROM prod
WHERE rn = 1
ORDER BY category;

-- Q22: Anomaly check - lines where shipping exceeds 50% of sales, by market | JOIN, WHERE with expression, GROUP BY
SELECT l.market, COUNT(*) AS lines_with_high_shipping, ROUND(SUM(f.net_profit), 2) AS net_profit_of_these_lines
FROM fact_sales f
JOIN dim_location l ON l.location_key = f.location_key
WHERE f.shipping_cost > 0.5 * f.sales
GROUP BY l.market
ORDER BY lines_with_high_shipping DESC;
