-- =====================================================================
-- Week 5: Load the cleaned CSV into MySQL using only SQL (MySQL 8.0+)
-- File 2 of 3. Run AFTER 01_create_schema.sql.
--
-- PART A  loads the CSV file into a staging table with LOAD DATA
-- PART B  copies the staging data into the dimension and fact tables
--
-- One-time setup for LOAD DATA LOCAL INFILE (see the notes at the end of this file):
--   (1) SET GLOBAL local_infile = 1;
--   (2) Workbench: Database > Manage Connections > your connection > Advanced tab >
--       "Others" box: OPT_LOCAL_INFILE=1  -> Close, then reconnect.
-- =====================================================================
USE financial_analytics;
SET NAMES utf8mb4;

-- ---------------------------------------------------------------------
-- PART A: staging table + LOAD DATA
-- ---------------------------------------------------------------------
DROP TABLE IF EXISTS clean_financial_data;

CREATE TABLE clean_financial_data (
    Row_ID INT,
    Order_ID VARCHAR(30),
    Order_Date DATE,
    Ship_Date DATE,
    Ship_Mode VARCHAR(50),
    Customer_ID VARCHAR(30),
    Customer_Name VARCHAR(100),
    Segment VARCHAR(50),
    City VARCHAR(100),
    State VARCHAR(100),
    Country VARCHAR(100),
    Postal_Code VARCHAR(20),
    Market VARCHAR(30),
    Region VARCHAR(50),
    Product_ID VARCHAR(40),
    Category VARCHAR(50),
    Sub_Category VARCHAR(50),
    Product_Name VARCHAR(255),
    Sales DECIMAL(18,5),
    Quantity INT,
    Discount DECIMAL(10,4),
    Profit DECIMAL(18,5),
    Shipping_Cost DECIMAL(18,5),
    Order_Priority VARCHAR(30),
    Cost DECIMAL(18,5),
    Gross_Profit DECIMAL(18,5),
    Operating_Expense DECIMAL(18,5),
    Net_Profit DECIMAL(18,5),
    Gross_Margin_Percent DECIMAL(10,2),
    Net_Margin_Percent DECIMAL(10,2),
    Cost_to_Revenue DECIMAL(10,4),
    `Year` INT,
    Quarter INT,
    `Month` INT,
    Month_Name VARCHAR(20),
    `Year_Month` VARCHAR(10),
    Day_of_Week VARCHAR(20),
    Shipping_Days INT,
    Sales_Outlier VARCHAR(5),
    Profit_Outlier VARCHAR(5)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;

LOAD DATA LOCAL INFILE
'C:/Users/tanis/OneDrive/Desktop/cs-vision-internship/data/clean/clean_financial_data.csv'
INTO TABLE clean_financial_data
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ','
OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\r\n'
IGNORE 1 LINES;

-- Check 1: must be 51290
SELECT COUNT(*) AS staging_rows FROM clean_financial_data;

-- Check 2: must show only "True" and "False" (if you see 'True\r' the line ending is wrong:
--          change '\r\n' to '\n' in the LOAD DATA statement and run Part A again)
SELECT Sales_Outlier, COUNT(*) AS n FROM clean_financial_data GROUP BY Sales_Outlier;

-- Check 3: staging totals (expected 12642501.91 and 114636.60)
SELECT ROUND(SUM(Sales), 2) AS total_sales, ROUND(SUM(Net_Profit), 2) AS total_net_profit FROM clean_financial_data;

-- ---------------------------------------------------------------------
-- PART B: staging table -> dimension tables and fact table
-- ---------------------------------------------------------------------
SET FOREIGN_KEY_CHECKS = 0;
TRUNCATE TABLE fact_sales;
TRUNCATE TABLE dim_date;
TRUNCATE TABLE dim_customer;
TRUNCATE TABLE dim_product;
TRUNCATE TABLE dim_location;
SET FOREIGN_KEY_CHECKS = 1;

INSERT INTO dim_date (date_key, year_num, quarter_num, month_num, month_name, month_label)
SELECT d, YEAR(d), QUARTER(d), MONTH(d), DATE_FORMAT(d, '%b'), DATE_FORMAT(d, '%Y-%m')
FROM (SELECT DISTINCT Order_Date AS d FROM clean_financial_data) AS x;

INSERT INTO dim_customer (customer_id, customer_name, segment)
SELECT DISTINCT Customer_ID, Customer_Name, Segment FROM clean_financial_data;

INSERT INTO dim_product (product_id, product_name, category, sub_category)
SELECT DISTINCT Product_ID, Product_Name, Category, Sub_Category FROM clean_financial_data;

INSERT INTO dim_location (market, region, country, state, city)
SELECT DISTINCT Market, Region, Country, State, City FROM clean_financial_data;

INSERT INTO fact_sales (row_id, order_id, order_date, ship_date, ship_mode, order_priority, customer_id,
                        product_key, location_key, sales, quantity, discount, profit, shipping_cost, cost, net_profit)
SELECT s.Row_ID, s.Order_ID, s.Order_Date, s.Ship_Date, s.Ship_Mode, s.Order_Priority, s.Customer_ID,
       p.product_key, l.location_key, s.Sales, s.Quantity, s.Discount, s.Profit, s.Shipping_Cost, s.Cost, s.Net_Profit
FROM clean_financial_data s
JOIN dim_product  p ON p.product_id = s.Product_ID AND p.product_name = s.Product_Name
                   AND p.category = s.Category AND p.sub_category = s.Sub_Category
JOIN dim_location l ON l.market = s.Market AND l.region = s.Region AND l.country = s.Country
                   AND l.state = s.State AND l.city = s.City;

-- Final check (expected: 51290 rows, 12642501.91 sales, 114636.60 net profit, 25035 orders)
SELECT COUNT(*) AS fact_rows, ROUND(SUM(sales), 2) AS total_sales, ROUND(SUM(net_profit), 2) AS total_net_profit,
       COUNT(DISTINCT order_id) AS distinct_orders
FROM fact_sales;

SELECT 'dim_date' AS table_name, COUNT(*) AS row_count FROM dim_date          -- expected 1430
UNION ALL SELECT 'dim_customer', COUNT(*) FROM dim_customer                   -- expected 1590
UNION ALL SELECT 'dim_product',  COUNT(*) FROM dim_product                    -- expected 10768
UNION ALL SELECT 'dim_location', COUNT(*) FROM dim_location;                  -- expected 3819

-- =====================================================================
-- NOTES
-- * Error 3948 / 2068 "Loading local data is disabled" or "file request rejected": do the one-time setup at the top
--   (server side: SET GLOBAL local_infile = 1;  client side: OPT_LOCAL_INFILE=1 in the Workbench connection).
-- * Warnings such as "Data truncated" / Note 1265 for the Cost and Net_Profit columns are harmless: the CSV holds long
--   decimals (for example 12.340000000000003) that MySQL rounds to 5 decimals. Check them with: SHOW WARNINGS LIMIT 20;
-- * If LOAD DATA cannot be enabled, use the alternative: 02a_insert_dimensions.sql + 02b_insert_fact_part1-5.sql.
-- =====================================================================
