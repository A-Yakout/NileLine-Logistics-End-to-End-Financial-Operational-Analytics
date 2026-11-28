use logistics_db;

/*
=========================================================
Data Cleaning & Transformation Phase
=========================================================
*/

ALTER VIEW vw_fact_shipments AS 
WITH deduplicated AS (
    SELECT
        *,
        ROW_NUMBER() OVER(PARTITION BY shipment_id ORDER BY order_date) AS rnk
    FROM fact_Shipments
),
prep_stage AS (
    -- المرحلة 1: تنضيف النصوص والأرقام والأبعاد فقط
    SELECT 
        shipment_id,
        order_date,
        shipped_date,
        arrived_dest_date,
        expected_delivery_date,
        actual_delivery_date,
        origin_branch_id,
        destination_branch_id,
        driver_id,
        merchant_id,
        CASE 
            WHEN LOWER(TRIM(shipment_status)) IN ('in-transit', 'in transit') THEN 'In-Transit'
            WHEN LOWER(TRIM(shipment_status)) IN ('return', 'returned')       THEN 'Returned'
            WHEN LOWER(TRIM(shipment_status)) IN ('canceled', 'cancelled')    THEN 'Cancelled'
            WHEN LOWER(TRIM(shipment_status)) = 'delivered'                   THEN 'Delivered'
            WHEN LOWER(TRIM(shipment_status)) = 'out for delivery'            THEN 'Out for Delivery'
            ELSE TRIM(shipment_status)
        END AS shipment_status,
        return_reason AS raw_return_reason,
        delivery_attempts,
        TRY_CAST(TRIM(REPLACE(weight_kg, 'kg', '')) AS DECIMAL(10, 2)) AS weight_kg,
        ROUND(ABS(length_cm), 2) AS length_cm,
        ROUND(width_cm, 2) AS width_cm,
        ROUND(NULLIF(height_cm, 0), 2) AS height_cm,
        TRY_CAST(TRIM(REPLACE(base_shipping_fee, 'EGP', '')) AS DECIMAL(10, 2)) AS base_shipping_fee,
        TRY_CAST(TRIM(REPLACE(shipping_cost, 'EGP', '')) AS DECIMAL(10, 2)) AS shipping_cost,
        cod_amount
    FROM deduplicated
    WHERE rnk = 1
),
calc_stage AS (
    -- المرحلة 2: حساب الأوزان وتنضيف سبب المرتجع بناءً على الداتا النضيفة
    SELECT 
        shipment_id,
        order_date,
        shipped_date,
        arrived_dest_date,
        expected_delivery_date,
        actual_delivery_date,
        origin_branch_id,
        destination_branch_id,
        driver_id,
        merchant_id,
        shipment_status,
        CASE 
            WHEN shipment_status <> 'Returned' THEN NULL
            WHEN raw_return_reason IS NULL OR TRIM(raw_return_reason) = '' THEN 'Not Specified'
            WHEN LOWER(TRIM(raw_return_reason)) = 'customer refused'   THEN 'Customer Refused'
            WHEN LOWER(TRIM(raw_return_reason)) = 'no answer'          THEN 'No Answer'
            WHEN LOWER(TRIM(raw_return_reason)) = 'wrong address'      THEN 'Wrong Address'
            WHEN LOWER(TRIM(raw_return_reason)) = 'damaged in transit' THEN 'Damaged in Transit'
            WHEN LOWER(TRIM(raw_return_reason)) = 'delayed delivery'   THEN 'Delayed Delivery'
            ELSE TRIM(raw_return_reason)
        END AS return_reason,
        delivery_attempts,
        weight_kg,
        length_cm,
        width_cm,
        height_cm,
        base_shipping_fee,
        COALESCE(
            shipping_cost,
            ROUND(AVG(shipping_cost) OVER (PARTITION BY destination_branch_id, shipment_status), 2)
        ) AS shipping_cost,
        ROUND((length_cm * width_cm * height_cm) / 1500.0, 2) AS volumetric_weight,
        CASE 
            WHEN COALESCE((length_cm * width_cm * height_cm) / 1500.0, 0) > weight_kg 
                THEN ROUND((length_cm * width_cm * height_cm) / 1500.0, 2)
            ELSE weight_kg
        END AS chargeable_weight,
        cod_amount
    FROM prep_stage
)
-- المرحلة 3: الحسابات المالية النهائية
SELECT 
    shipment_id,
    order_date,
    shipped_date,
    arrived_dest_date,
    expected_delivery_date,
    actual_delivery_date,
    origin_branch_id,
    destination_branch_id,
    driver_id,
    merchant_id,
    shipment_status,
    return_reason,
    delivery_attempts,
    weight_kg,
    length_cm,
    width_cm,
    height_cm,
    base_shipping_fee,
    shipping_cost,
    volumetric_weight,
    chargeable_weight,
    CASE 
        WHEN chargeable_weight > 3 THEN ROUND(chargeable_weight - 3, 2)
        ELSE 0 
    END AS extra_weight_kg,
    base_shipping_fee + (CASE WHEN chargeable_weight > 3 THEN ROUND(chargeable_weight - 3, 2) ELSE 0 END) AS total_revenue,
    cod_amount,
	DATEDIFF(DAY, order_date, arrived_dest_date) AS days_to_dest,
	DATEDIFF(DAY, shipped_date, actual_delivery_date) AS days_to_delivered,
	DATEDIFF(DAY, order_date, actual_delivery_date) AS total_lead_time,
	DATEDIFF(DAY, arrived_dest_date, actual_delivery_date) AS last_mile_days,
	CASE 
		WHEN actual_delivery_date IS NULL THEN NULL
		WHEN actual_delivery_date > expected_delivery_date THEN 1 
		ELSE 0 
	END AS is_delayed
FROM calc_stage;

/*
=========================================================
*/
CREATE VIEW vw_dim_driver AS
SELECT *
FROM dim_drivers

CREATE VIEW vw_dim_branch AS
SELECT *
FROM dim_branches

CREATE VIEW vw_dim_merchant AS
SELECT *
FROM dim_merchants

CREATE VIEW vw_fact_branch_expenses AS
SELECT *
FROM fact_branch_expenses


/*
Creating Dimention Table for Date
*/
DECLARE @StartDate DATE = (SELECT MIN(CAST(order_date AS DATE)) FROM vw_fact_shipments);
DECLARE @EndDate   DATE = (SELECT MAX(CAST(order_date AS DATE)) FROM vw_fact_shipments);

WITH DateSeries AS (
    SELECT @StartDate AS full_date
    UNION ALL
    SELECT DATEADD(DAY, 1, full_date)
    FROM DateSeries
    WHERE full_date < @EndDate
)
SELECT 
    full_date,
    YEAR(full_date)              AS [year],
    DATEPART(QUARTER, full_date) AS [quarter],
    MONTH(full_date)             AS month_number,
    DATENAME(MONTH, full_date)   AS month_name,
    FORMAT(full_date, 'yyyy-MM') AS year_month,
    DATENAME(WEEKDAY, full_date) AS day_name
INTO dim_date
FROM DateSeries
OPTION (MAXRECURSION 0);

SELECT 
	*
FROM dim_date