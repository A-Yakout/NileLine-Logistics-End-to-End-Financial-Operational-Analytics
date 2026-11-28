use logistics_db;

/*
=============================
Data Profiling Phase
=============================
*/
-- Fact Shipments
-- Checking for duplicates

SELECT *
FROM fact_shipments

SELECT
	shipment_id,
	COUNT(*) as cnt_rows
FROM fact_shipments
GROUP BY shipment_id 
HAVING COUNT(*) > 1
	
SELECT
	COUNT(*) AS all_rows,
	COUNT(DISTINCT shipment_id) as unique_rows,
	COUNT(*) - COUNT(DISTINCT shipment_id) as diff
FROM fact_shipments
-- There are 703 duplicates

-- Length & Pattern Profiling
SELECT
	MIN(LEN(shipment_id)) as min_length,
	MAX(LEN(shipment_id)) as max_length
FROM fact_shipments


-- Checking Columns Data Types
SELECT 
	COLUMN_NAME,
	DATA_TYPE
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_NAME = 'fact_shipments'


-- Checking Base fee Column (Data Type : nvarchar)
SELECT 
    base_shipping_fee, 
    COUNT(*) AS error_count
FROM fact_shipments
WHERE TRY_CAST(base_shipping_fee AS FLOAT) IS NULL
  AND base_shipping_fee IS NOT NULL
GROUP BY base_shipping_fee;
-- Must Remove "EGP" to change the data type into numeric column


-- Checking Shipping Cost Column (Data Type : nvarchar)
SELECT 
    shipping_cost, 
    COUNT(*) AS error_count
FROM fact_shipments
WHERE TRY_CAST(shipping_cost AS FLOAT) IS NULL
  AND shipping_cost IS NOT NULL
GROUP BY shipping_cost;
-- Must Remove "EGP" to change the data type into numeric column

-- NULLS In shipping Cost
SELECT 
    *
FROM fact_shipments
WHERE shipping_cost = 'N/A'
--212 nulls in the table


-- Checking weight Column (Data Type : nvarchar)
SELECT 
    weight_kg, 
    COUNT(*) AS error_count
FROM fact_shipments
WHERE TRY_CAST(weight_kg AS FLOAT) IS NULL
  AND weight_kg IS NOT NULL
GROUP BY weight_kg;
-- Must Remove "kg" to change the data type into numeric column



-- Boundaries & Outliers
SELECT
	MIN(order_date) as first_order,
	MAX(order_date) as last_order,
	MIN(length_cm) as min_length,
	MAX(length_cm) as max_length,
	MIN(width_cm) as min_width,
	MAX(width_cm) as max_width,
	MIN(height_cm) as min_height,
	MAX(height_cm) as max_height,
	MIN(cod_amount) as min_cod,
	MAX(cod_amount) as max_cod
	--MIN(shipping_cost) as min_cost,
	--MAX(shipping_cost) as max_cost 
	--identify if there are any outliers or values in negative (But first change column data type to the right one)
FROM fact_shipments

SELECT
	*
FROM fact_shipments
WHERE 
-- length_cm < 0
height_cm = 0

-- 238 parcels with negative length
-- 237 parcels with zero height

SELECT 
	shipment_status, 
	COUNT(*) AS Status_Count
FROM fact_shipments
GROUP BY shipment_status
ORDER BY Status_Count DESC;
--In Transit & In-Transit
--Returned,Return
--Cancelled, Canceled


SELECT
	return_reason,
	COUNT(*) as cnt_rows
FROM fact_shipments
WHERE shipment_status IN ('Returned','Return')
GROUP BY return_reason
ORDER BY cnt_rows DESC
-- 505 nulls in return_reason WHEN Status is Returned

SELECT
	delivery_attempts,
	COUNT(*) AS cont_rows
FROM fact_shipments
GROUP BY delivery_attempts


----------------------------------------------------------------------------
-- Drivers Table
-- Checking for duplicates
SELECT 
	COUNT(*) AS all_rows,
	COUNT(DISTINCT driver_id) as unique_driver,
	COUNT(*) - COUNT(DISTINCT driver_id) as diff
FROM dim_drivers

-- Checking Columns Data Types
SELECT 
	COLUMN_NAME,
	DATA_TYPE
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_NAME = 'dim_drivers'

-- Exploring Categories
SELECT
	--DISTINCT driver_name 
	--DISTINCT contract_type
	DISTINCT vehicle_type
FROM dim_drivers 



---------------------------------------------------------------------------
-- Branches Table
-- Checking for duplicates
SELECT 
	COUNT(*) AS all_rows,
	COUNT(DISTINCT branch_id) as unique_driver,
	COUNT(*) - COUNT(DISTINCT branch_id) as diff
FROM dim_branches

-- Checking Columns Data Types
SELECT 
	COLUMN_NAME,
	DATA_TYPE
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_NAME = 'dim_branches'

-- Exploring Categories
SELECT
	--DISTINCT branch_name 
	--DISTINCT city
	DISTINCT branch_type
FROM dim_branches


-------------------------------------------------------------------------
-- Fact Branch Expenses
SELECT *
FROM fact_branch_expenses

-- Checking Columns Data Types
SELECT 
	COLUMN_NAME,
	DATA_TYPE
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_NAME = 'fact_branch_expenses'

-- Checking for duplicates
SELECT 
	COUNT(*) AS all_rows,
	COUNT(DISTINCT expense_id) as unique_row,
	COUNT(*) - COUNT(DISTINCT expense_id) as diff
FROM fact_branch_expenses


-----------------------------------------------------------------------
-- Merchants Table
SELECT *
FROM dim_merchants


-- Checking Columns Data Types
SELECT 
	COLUMN_NAME,
	DATA_TYPE
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_NAME = 'dim_merchants'

-- Checking for duplicates
SELECT 
	COUNT(*) AS all_rows,
	COUNT(DISTINCT merchant_id) as unique_store,
	COUNT(*) - COUNT(DISTINCT merchant_id) as diff
FROM dim_merchants

-- Exploring Categories
SELECT
	--DISTINCT merchant_name 
	--DISTINCT business_category
	--DISTINCT account_tier
	DISTINCT city
FROM dim_merchants