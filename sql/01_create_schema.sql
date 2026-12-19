-- =====================================================================
-- Week 5: SQL and Financial Data Management
-- File 1 of 3: Create the database and tables (MySQL 8.0+)
-- Design: star schema = 1 fact table + 4 dimension tables
-- =====================================================================
CREATE DATABASE IF NOT EXISTS financial_analytics;
USE financial_analytics;

DROP TABLE IF EXISTS fact_sales;
DROP TABLE IF EXISTS dim_date;
DROP TABLE IF EXISTS dim_customer;
DROP TABLE IF EXISTS dim_product;
DROP TABLE IF EXISTS dim_location;

-- Dimension: calendar
CREATE TABLE dim_date (
    date_key     DATE        NOT NULL PRIMARY KEY,
    year_num     SMALLINT    NOT NULL,
    quarter_num  TINYINT     NOT NULL,
    month_num    TINYINT     NOT NULL,
    month_name   VARCHAR(10) NOT NULL,
    month_label  CHAR(7)     NOT NULL          -- e.g. 2013-04
);

-- Dimension: customers
CREATE TABLE dim_customer (
    customer_id   VARCHAR(20) NOT NULL PRIMARY KEY,
    customer_name VARCHAR(60) NOT NULL,
    segment       VARCHAR(20) NOT NULL
);

-- Dimension: products (surrogate key, because Product_ID alone is not unique in the source data)
CREATE TABLE dim_product (
    product_key  INT          NOT NULL AUTO_INCREMENT PRIMARY KEY,
    product_id   VARCHAR(20)  NOT NULL,
    product_name VARCHAR(150) NOT NULL,
    category     VARCHAR(30)  NOT NULL,
    sub_category VARCHAR(30)  NOT NULL,
    UNIQUE KEY uq_product (product_id, product_name, category, sub_category)
);

-- Dimension: locations
CREATE TABLE dim_location (
    location_key INT         NOT NULL AUTO_INCREMENT PRIMARY KEY,
    market       VARCHAR(20) NOT NULL,
    region       VARCHAR(30) NOT NULL,
    country      VARCHAR(50) NOT NULL,
    state        VARCHAR(60) NOT NULL,
    city         VARCHAR(60) NOT NULL,
    UNIQUE KEY uq_location (market, region, country, state, city)
);

-- Fact table: one row per order line (transaction level)
-- order_id is NOT unique in the source data (the same id is reused), so row_id is the primary key.
CREATE TABLE fact_sales (
    row_id         INT           NOT NULL PRIMARY KEY,
    order_id       VARCHAR(20)   NOT NULL,
    order_date     DATE          NOT NULL,
    ship_date      DATE          NOT NULL,
    ship_mode      VARCHAR(20)   NOT NULL,
    order_priority VARCHAR(15)   NOT NULL,
    customer_id    VARCHAR(20)   NOT NULL,
    product_key    INT           NOT NULL,
    location_key   INT           NOT NULL,
    sales          DECIMAL(14,4) NOT NULL,
    quantity       INT           NOT NULL,
    discount       DECIMAL(6,4)  NOT NULL,
    profit         DECIMAL(14,4) NOT NULL,   -- gross profit
    shipping_cost  DECIMAL(14,4) NOT NULL,   -- operating expense
    cost           DECIMAL(14,4) NOT NULL,   -- sales - profit
    net_profit     DECIMAL(14,4) NOT NULL,   -- profit - shipping_cost
    INDEX idx_order_id (order_id),
    CONSTRAINT fk_fact_date     FOREIGN KEY (order_date)  REFERENCES dim_date (date_key),
    CONSTRAINT fk_fact_customer FOREIGN KEY (customer_id) REFERENCES dim_customer (customer_id),
    CONSTRAINT fk_fact_product  FOREIGN KEY (product_key) REFERENCES dim_product (product_key),
    CONSTRAINT fk_fact_location FOREIGN KEY (location_key) REFERENCES dim_location (location_key)
);
