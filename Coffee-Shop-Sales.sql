CREATE DATABASE CoffeeShopSales
GO

USE CoffeeShopSales
GO

--1. Data quality check
--1.1. Check the number of rows and the data structure

-- Total number of rows in the table
SELECT COUNT(*) AS Total_rows
FROM dbo.[Coffee-Shop-Sales-Clean]
GO

-- Preview 10 rows of data
SELECT TOP 10 *
FROM dbo.[Coffee-Shop-Sales-Clean]
GO

--1.2. Check for missing and invalid values
-- Find the rows where revenue differs from transaction_qty * unit_price
SELECT TOP 20
	transaction_id, transaction_qty,
	unit_price, revenue,
	transaction_qty * unit_price AS calculated_revenue
FROM dbo.[Coffee-Shop-Sales-Clean]
WHERE ABS(
	revenue - transaction_qty * unit_price
) > 0.01
ORDER BY ABS(
	revenue - transaction_qty * unit_price
) DESC
GO

--2. Overview KPI Analysis
-- Total Revenue, Number of Orders, Number of Products, and AOV
SELECT
	SUM(revenue) AS total_revenue,
	COUNT(DISTINCT transaction_id) AS total_orders,
	SUM(transaction_qty) AS total_items_sold,
	CAST(
		1.0 * SUM(revenue) / NULLIF(COUNT(DISTINCT transaction_id), 0) AS DECIMAL(12,2)
	) AS average_order_value
FROM dbo.[Coffee-Shop-Sales-Clean]

--3. Revenue analysis over time
--3.1. Revenue by day
-- Monitor daily revenue, identify any unusual increases or decreases, and use this as a basis for trend analysis
SELECT
	CAST(transaction_datetime AS DATE) AS sales_date,
	SUM(revenue) AS daily_revenue,
	COUNT(DISTINCT transaction_id) AS total_orders,
	SUM(transaction_qty) AS total_items_sold
FROM dbo.[Coffee-Shop-Sales-Clean]
GROUP BY CAST(transaction_datetime AS DATE)
ORDER BY sales_date
GO

--3.2. Monthly revenue
-- Compare revenue across months. Separating the year and month helps avoid incorrectly grouping the same month from different years together
SELECT
	YEAR(transaction_datetime) AS sales_year,
	MONTH(transaction_datetime) AS sales_month,
	SUM(revenue) AS monthly_revenue,
	COUNT(DISTINCT transaction_id) AS total_orders
FROM dbo.[Coffee-Shop-Sales-Clean]
GROUP BY 
	YEAR(transaction_datetime),
	MONTH(transaction_datetime)
ORDER BY sales_year, sales_month
GO

--3.3. Revenue by day of the week
-- Identify the days of the week with high revenue and order volume
-- DATEFIRST 1: Monday = 1, Sunday =7
SET DATEFIRST 1

SELECT
	DATEPART(WEEKDAY, transaction_datetime) AS weekday_number,
	DATENAME(WEEKDAY, transaction_datetime) AS weekday_name,
	SUM(revenue) AS total_revenue,
	COUNT(DISTINCT transaction_id) AS total_orders,
	CAST(
		1.0 * SUM(revenue)/ NULLIF(COUNT(DISTINCT transaction_id),0) AS DECIMAL(12,2)
	) AS AOV
FROM dbo.[Coffee-Shop-Sales-Clean]
GROUP BY
	DATEPART(WEEKDAY, transaction_datetime),
	DATENAME(WEEKDAY, transaction_datetime)
ORDER BY weekday_number
GO

-- 3.4. Hourly revenue
-- Identify peak sales hours to inform staffing arrangements and the planning of promotional programs
SELECT
	DATEPART(HOUR, transaction_datetime) AS sales_hour,
	SUM(revenue) AS total_revenue,
	COUNT(DISTINCT transaction_id) AS total_orders,
	SUM(transaction_qty) AS  items_sold
FROM dbo.[Coffee-Shop-Sales-Clean]
GROUP BY DATEPART(HOUR, transaction_datetime)
ORDER BY sales_hour
GO

--4. Product Analysis
--4.1. Revenue by product category
--Identify the categories that contribute the most to revenue, along with the revenue share for each group. 
--The revenue_share_pct metric facilitates comparisons of the relative contribution across different categories
SELECT
	product_category,
	SUM(revenue) AS total_revenue,
	SUM(transaction_qty) AS  items_sold,
	COUNT(DISTINCT transaction_id) AS total_orders,
	CAST(
		100.0 * SUM(revenue) / NULLIF(SUM(SUM(revenue)) OVER(), 0) AS DECIMAL(6,2)
	) AS revenue_share_pct
FROM dbo.[Coffee-Shop-Sales-Clean]
GROUP BY product_category
ORDER BY total_revenue DESC
GO

--4.2. Top 10 product categories by revenue
-- Identify the products with the highest revenue to understand which product categories are contributing the most to the business
SELECT TOP 10
	product_type,
	SUM(revenue) AS total_revenue,
	SUM(transaction_qty) AS  items_sold,
	COUNT(DISTINCT transaction_id) AS total_orders
FROM dbo.[Coffee-Shop-Sales-Clean]
GROUP BY product_type
ORDER BY total_revenue DESC
GO

--4.3. Top 15 products detailed by revenue
-- Identify the specific products that generate the highest revenue, rather than just looking at the category level
SELECT TOP 15
	product_category,
	product_type,
	product_detail,
	SUM(revenue) AS total_revenue,
	SUM(transaction_qty) AS  items_sold,
	CAST(
		AVG(1.0 * unit_price) AS DECIMAL(10,2)
	) AS avg_unit_price
FROM dbo.[Coffee-Shop-Sales-Clean]
GROUP BY 
	product_category,
	product_type,
	product_detail
ORDER BY total_revenue DESC
GO

--4.4. Compare selling prices and sales quantities
-- Provide data to compare best-selling products with products that have a high average selling price
SELECT
	product_category,
	product_type,
	product_detail,
	AVG(1.0 * unit_price) AS avg_unit_price,
	SUM(revenue) AS total_revenue,
	SUM(transaction_qty) AS items_sold
FROM dbo.[Coffee-Shop-Sales-Clean]
GROUP BY 
	product_category,
	product_type,
	product_detail
ORDER BY items_sold DESC
GO

--5. Store Analysis
--5.1. KPIs by individual store
-- Compare revenue, number of orders, AOV, and average number of items per order across stores
SELECT
	store_location,
	SUM(revenue) AS total_revenue,
	SUM(transaction_qty) AS items_sold,
	COUNT(DISTINCT transaction_id) AS total_orders,
	CAST(
		1.0 * SUM(revenue) / NULLIF(COUNT(DISTINCT transaction_id), 0) AS DECIMAL(12,2)	
	) AS AOV,
	CAST(
		1.0 * SUM(transaction_qty) / NULLIF(COUNT(DISTINCT transaction_id), 0) AS DECIMAL(10,2)	
	) AS items_per_order
FROM dbo.[Coffee-Shop-Sales-Clean]
GROUP BY store_location
ORDER BY total_revenue DESC
GO

--5.2. Top 10 stores by AOV
-- Find the store with the highest average order value
SELECT TOP 10
	store_location,
	COUNT(DISTINCT transaction_id) AS total_orders,
	SUM(revenue) AS total_revenue,
	CAST(
		1.0 * SUM(revenue) / NULLIF(COUNT(DISTINCT transaction_id), 0) AS DECIMAL(12,2)	
	) AS AOV
FROM dbo.[Coffee-Shop-Sales-Clean]
GROUP BY store_location
ORDER BY AOV DESC
GO

--5.3. Revenue share and cumulative revenue by store
-- Identify the stores that contribute the most to revenue and determine whether a small number of stores account for the majority of total revenue
WITH StoreRevenue AS (
	SELECT
		store_location,
		SUM(revenue) AS total_revenue
	FROM dbo.[Coffee-Shop-Sales-Clean]
	GROUP BY store_location
),
StoreShare AS (
	SELECT
		store_location,
		total_revenue,
		100.0 * total_revenue / NULLIF(SUM(total_revenue) OVER (), 0) AS revenue_share_pct
	FROM StoreRevenue
)
SELECT 
	store_location,
	total_revenue,
	CAST(
		SUM(revenue_share_pct) OVER (
			ORDER BY total_revenue DESC
			ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
		) AS DECIMAL(6,2)
	) AS cumulative_revenue_share_pct
FROM StoreShare
ORDER BY total_revenue DESC
GO

--6. Analysis of time slots by individual store
--6.1. Revenue by store, day of the week, and time of day
SET DATEFIRST 1

SELECT
	store_location,
	DATEPART(WEEKDAY, transaction_datetime) AS weekday_number,
	DATEPART(HOUR, transaction_datetime) AS sales_hour,
	SUM(revenue) AS total_revenue,
	COUNT(DISTINCT transaction_id) AS total_orders
FROM dbo.[Coffee-Shop-Sales-Clean]
GROUP BY 
	store_location,
	DATEPART(WEEKDAY, transaction_datetime),
	DATEPART(HOUR, transaction_datetime)
ORDER BY 
	store_location,
	weekday_number,
	sales_hour
GO

--6.2. Product portfolio composition at the store with the highest revenue
-- Identify the product categories that contribute the most to revenue at the top-performing store
WITH TopStore AS (
	SELECT TOP 1 store_location
	FROM dbo.[Coffee-Shop-Sales-Clean]
	GROUP BY store_location
	ORDER BY SUM(revenue) DESC
)
SELECT 
	s.store_location, 
	s.product_category,
	SUM(s.revenue) AS total_revenue,
	SUM(s.transaction_qty) AS items_sold
FROM dbo.[Coffee-Shop-Sales-Clean] AS s
INNER JOIN TopStore AS t ON s.store_location = t.store_location
GROUP BY 
	s.store_location, 
	s.product_category
ORDER BY total_revenue DESC
GO

--7. Check prices and unusual values
--7.1. Price ladder by category
-- Examine price ranges and compare average price levels across categories
SELECT
	product_category,
	COUNT(unit_price) AS price_count,
	MIN(unit_price) AS min_price,
	MAX(unit_price) AS max_price,
	AVG(1.0 * unit_price) AS avg_price
FROM dbo.[Coffee-Shop-Sales-Clean]
GROUP BY product_category
ORDER BY avg_price DESC
GO

--7.2. Check the highest unit prices
-- Examine the outliers and verify whether they represent legitimate high-priced products or data that requires review
SELECT TOP 10
	transaction_datetime,
	store_location,
	product_category,
	product_type,
	product_detail,
	transaction_qty,
	unit_price,
	revenue
FROM dbo.[Coffee-Shop-Sales-Clean]
ORDER BY unit_price DESC
GO