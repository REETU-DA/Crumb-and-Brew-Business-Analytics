-- Check 1: Total records in all tables

SELECT 'customers' AS table_name, COUNT(*) AS total_rows FROM customers
UNION ALL
SELECT 'employees', COUNT(*) FROM employees
UNION ALL
SELECT 'ingredients', COUNT(*) FROM ingredients
UNION ALL
SELECT 'inventory_monthly', COUNT(*) FROM inventory_monthly
UNION ALL
SELECT 'order_items', COUNT(*) FROM order_items
UNION ALL
SELECT 'orders', COUNT(*) FROM orders
UNION ALL
SELECT 'outlets', COUNT(*) FROM outlets
UNION ALL
SELECT 'payments', COUNT(*) FROM payments
UNION ALL
SELECT 'product_recipes', COUNT(*) FROM product_recipes
UNION ALL
SELECT 'products', COUNT(*) FROM products
UNION ALL
SELECT 'promotions', COUNT(*) FROM promotions
ORDER BY table_name;


-- Check 2: Verify important table row counts

SELECT 'Orders' AS table_name, COUNT(*) AS total_rows
FROM orders
UNION ALL
SELECT 'Order_Items', COUNT(*) FROM order_items
UNION ALL
SELECT 'Inventory_Monthly', COUNT(*) FROM inventory_monthly
UNION ALL
SELECT 'Payments', COUNT(*) FROM payments;


-- Check 3: Check sample records

SELECT * FROM orders LIMIT 5;

SELECT * FROM order_items LIMIT 5;

SELECT * FROM inventory_monthly LIMIT 5;


-- Check 4: Verify foreign key relationships


SELECT
	conrelid::regclass AS table_name ,
	conname AS constraint_name,
	confrelid :: regclass AS referenced_table
FROM pg_constraint
WHERE contype = 'f'
  AND connamespace = 'public'::regnamespace
ORDER BY table_name;



-- Business Overview KPIs


WITH sales AS (
 SELECT
  COUNT(*) AS total_orders,

  COUNT(*) FILTER (
	WHERE order_status = 'Completed'
  ) AS completed_orders,

  SUM(net_item_sales_inr)FILTER (
	WHERE order_status ='Completed'
  )AS net_sales 
 FROM orders 
),


inventory_cost AS (
 SELECT
	SUM(recipe_consumption_cost_inr) AS ingredient_cost,

	SUM(wastage_qty*unit_cost_inr) AS wastage_cost
 FROM inventory_monthly	
)

SELECT 
 sales.total_orders,
 sales.completed_orders,
 sales.net_sales,
 inventory_cost.ingredient_cost,

 sales.net_sales
 - inventory_cost.ingredient_cost
 - inventory_cost.wastage_cost AS  estimated_profit,

 ROUND (
(
	(sales.net_sales
	-inventory_cost.ingredient_cost
	-inventory_cost.wastage_cost)
	/NULLIF(sales.net_sales,0)
)*100,2
 ) AS profit_margin_pct


FROM sales
CROSS JOIN inventory_cost;


--Monthly Revenue trend 

SELECT
 DATE_TRUNC('month' , order_timestamp):: date AS 
revenue_month,
 SUM(net_item_sales_inr) AS net_sales

FROM orders

WHERE order_status ='Completed'

GROUP BY DATE_TRUNC('month', order_timestamp)

ORDER BY revenue_month;

-- Outlet-wise revenue 

SELECT 
 o.outlet_id,
 ot.outlet_name,
 SUM(o.net_item_sales_inr) AS net_sales 

FROM orders o

JOIN outlets ot 
 ON o.outlet_id = ot.outlet_id

WHERE o.order_status = 'Completed'

GROUP BY 
 o.outlet_id,
 ot.outlet_name

ORDER BY net_sales DESC;

-- Order status Distribution 

SELECT 
 order_status,
 COUNT(*) AS total_orders,
 ROUND(
   COUNT(*) * 100/ SUM(COUNT(*)) OVER(),2
 ) AS order_percentage
 
FROM orders

GROUP BY order_status

ORDER BY total_orders DESC;


--Completed order rate

SELECT 
 COUNT(*) AS total_orders,
 COUNT(*) FILTER(
WHERE order_status = 'Completed'
 ) AS completed_orders,

 ROUND(
	COUNT(*) FILTER(
WHERE order_status = 'Completed'
 )*100/NULLIF(COUNT(*) ,0),2
 ) AS completed_order_rate_pct

FROM orders; 


--Category-wise net sales

SELECT
    p.category,
    SUM(oi.line_net_amount_inr) AS net_sales

FROM order_items oi

JOIN orders o
    ON oi.order_id = o.order_id

JOIN products p
    ON oi.product_id = p.product_id

WHERE o.order_status = 'Completed'

GROUP BY p.category

ORDER BY net_sales DESC;

-- Top 5 products by net sales

SElECT
  p.product_name,
  p.category,
  SUM(oi.line_net_amount_inr)AS net_sales 


FROM order_items oi

JOIN orders o
on oi.order_id = o.order_id

JOIN products p 
on oi.product_id = p.product_id

WHERE o.order_status = 'Completed'

GROUP BY 
 p.product_id,
 p.product_name,
 p.category

ORDER BY net_sales DESC

LIMIT 5;


-- Outlet-wise category sales

SELECT
	 ot.outlet_name,
	 p.category,
	 SUM(oi.line_net_amount_inr) as net_sales

FROM order_items oi 

JOIN orders o 
 ON oi.order_id = o.order_id

JOIN products p 
 ON oi.product_id = p.product_id

JOIN outlets ot
 ON o.outlet_id = ot.outlet_id

WHERE  o.order_status = 'Completed' 

GROUP BY 
 ot.outlet_name,
 p.category

ORDER BY 
ot.outlet_name,
net_sales DESC;


-- Order channel distribution

SELECT
    order_channel,
    COUNT(*) AS total_orders,

    ROUND(
        COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (),
        2
    ) AS order_percentage

FROM orders

GROUP BY order_channel

ORDER BY total_orders DESC;


-- Total ingredient consumption cost

SELECT
    SUM(recipe_consumption_cost_inr) AS total_ingredient_cost

FROM inventory_monthly;

-- Total ingredient wastage cost

SELECT
    SUM(wastage_qty * unit_cost_inr) AS total_wastage_cost

FROM inventory_monthly;


-- Most consumed ingredients
SELECT 
	i.ingredient_name,
	i.base_unit,
	SUM(im.recipe_consumption_qty) AS total_consumption

FROM inventory_monthly im

JOIN ingredients i 
 ON im.ingredient_id = i.ingredient_id

GROUP BY 
	 i.ingredient_id,
    i.ingredient_name,
    i.base_unit

ORDER BY total_consumption DESC

LIMIT 10;


-- Highest unit cost ingredients

SELECT
    ingredient_name,
    base_unit,
    unit_cost_inr

FROM ingredients

ORDER BY unit_cost_inr DESC

LIMIT 10;


-- Monthly wastage trend

SELECT
    inventory_month,

 SUM(wastage_qty * unit_cost_inr) AS wastage_cost,

 ROUND(
   SUM(wastage_qty * unit_cost_inr) * 100.0
   / NULLIF(
         SUM(recipe_consumption_cost_inr)
      + SUM(wastage_qty * unit_cost_inr), 0
        ),
        2
) AS wastage_rate_pct

FROM inventory_monthly

GROUP BY inventory_month

ORDER BY inventory_month;

 -- Top 5 ingredients by wastage cost

SELECT
    i.ingredient_name,
    i.base_unit,

    SUM(im.wastage_qty) AS total_wastage_qty,

    SUM(im.wastage_qty * im.unit_cost_inr) AS total_wastage_cost

FROM inventory_monthly im

JOIN ingredients i
    ON im.ingredient_id = i.ingredient_id

GROUP BY
    i.ingredient_id,
    i.ingredient_name,
    i.base_unit

ORDER BY total_wastage_cost DESC

LIMIT 5;
	
	
-- Wastage cost and rate for each outlet

SELECT
    ot.outlet_name,

    -- Total wastage cost in INR
    SUM(im.wastage_qty * im.unit_cost_inr) AS wastage_cost,

    -- Wastage as a percentage of total ingredient cost
    ROUND(
        SUM(im.wastage_qty * im.unit_cost_inr) * 100.0
        / NULLIF(
          SUM(im.recipe_consumption_cost_inr)
         + SUM(im.wastage_qty * im.unit_cost_inr),
         0
        ),
        2
    ) AS wastage_rate_pct

FROM inventory_monthly im

JOIN outlets ot
    ON im.outlet_id = ot.outlet_id

GROUP BY
    ot.outlet_id,
    ot.outlet_name

ORDER BY
    wastage_cost DESC;	

-- Latest available stock by ingredient

SELECT
    i.ingredient_name,
    im.base_unit,
    SUM(im.closing_qty) AS total_closing_stock

FROM inventory_monthly im

JOIN ingredients i
    ON im.ingredient_id = i.ingredient_id

WHERE im.inventory_month = (
    SELECT MAX(inventory_month)
    FROM inventory_monthly
)

GROUP BY
    i.ingredient_id,
    i.ingredient_name,
    im.base_unit

ORDER BY
    total_closing_stock DESC;

--Monthly estimated profit

WITH monthly_sales AS (
    SELECT
        DATE_TRUNC('month', order_timestamp)::date AS month,
        SUM(net_item_sales_inr) AS net_sales
    FROM orders
    WHERE order_status = 'Completed'
    GROUP BY DATE_TRUNC('month', order_timestamp)
),

monthly_cost AS (
    SELECT
        inventory_month AS month,
        SUM(recipe_consumption_cost_inr) AS ingredient_cost,
        SUM(wastage_qty * unit_cost_inr) AS wastage_cost
    FROM inventory_monthly
    GROUP BY inventory_month
)

SELECT
    s.month,
    s.net_sales,
    c.ingredient_cost,
    c.wastage_cost,

    s.net_sales
    - c.ingredient_cost
    - c.wastage_cost AS estimated_profit

FROM monthly_sales s

JOIN monthly_cost c
    ON s.month = c.month

ORDER BY s.month;

--OUTLET-wise esytimated profit 

-- Outlet-wise estimated profit

WITH outlet_sales AS (
    SELECT
        outlet_id,
        SUM(net_item_sales_inr) AS net_sales
    FROM orders
    WHERE order_status = 'Completed'
    GROUP BY outlet_id
),

outlet_cost AS (
    SELECT
        outlet_id,
        SUM(recipe_consumption_cost_inr) AS ingredient_cost,
        SUM(wastage_qty * unit_cost_inr) AS wastage_cost
    FROM inventory_monthly
    GROUP BY outlet_id
)

SELECT
    ot.outlet_name,
    s.net_sales,
    c.ingredient_cost,
    c.wastage_cost,
    s.net_sales - c.ingredient_cost - c.wastage_cost
        AS estimated_profit
FROM outlets ot
JOIN outlet_sales s
    ON ot.outlet_id = s.outlet_id
JOIN outlet_cost c
    ON ot.outlet_id = c.outlet_id
ORDER BY estimated_profit DESC;

-- Monthly estimated profit by outlet 

WITH monthly_sales AS (
    SELECT
        DATE_TRUNC('month', order_timestamp)::date AS month,
        outlet_id,
        SUM(net_item_sales_inr) AS net_sales
    FROM orders
    WHERE order_status = 'Completed'
    GROUP BY
        DATE_TRUNC('month', order_timestamp),
        outlet_id
),

monthly_cost AS (
    SELECT
        inventory_month AS month,
        outlet_id,
        SUM(recipe_consumption_cost_inr) AS ingredient_cost,
        SUM(wastage_qty * unit_cost_inr) AS wastage_cost
    FROM inventory_monthly
    GROUP BY
        inventory_month,
        outlet_id
)

SELECT
    ot.outlet_name,
    s.month,

    s.net_sales
    - c.ingredient_cost
    - c.wastage_cost AS estimated_profit

FROM monthly_sales s

JOIN monthly_cost c
    ON s.month = c.month
    AND s.outlet_id = c.outlet_id

JOIN outlets ot
    ON s.outlet_id = ot.outlet_id

ORDER BY
    s.month,
    ot.outlet_name;



-- REVENUE vs estimated PROFIT by outlet

WITH outlet_sales AS (
	SELECT
		outlet_id,
		SUM(net_item_sales_inr) AS net_sales
	FROM orders
	WHERE order_status = 'Completed' 
	GROUP BY outlet_id
),

outlet_cost AS(
	 SELECT 
	 	outlet_id,
		SUM(recipe_consumption_cost_inr) AS ingredient_cost,
		SUM(wastage_qty*unit_cost_inr) AS wastage_cost
	FROM inventory_monthly
	GROUP BY outlet_id
)

SELECT
	ot.outlet_name,
	s.net_sales,

	s.net_sales
	-c.ingredient_cost
    - c.wastage_cost AS estimated_profit

FROM outlets ot 

JOIN outlet_sales s
ON ot.outlet_id = s.outlet_id

JOIN outlet_cost c
ON ot.outlet_id = c.outlet_id

ORDER BY s.net_sales DESC;

-- Overall order Cancellation rate
-- Cancellation Rate View

CREATE VIEW cancellation_rate AS
SELECT
    COUNT(*) AS total_orders,
    COUNT(*) FILTER (
        WHERE order_status = 'Cancelled'
    ) AS cancelled_orders,
    ROUND(
        COUNT(*) FILTER (
            WHERE order_status = 'Cancelled'
        ) * 100.0 / NULLIF(COUNT(*), 0),
        2
    ) AS cancellation_rate_pct
FROM orders;
SELECT * FROM cancellation_rate;


-- Cancellation by Channel and Fulfilment

CREATE view Cancellation_by_Channel_Fulfilment AS 
SELECT
	order_channel,
	fulfilment_type,
	COUNT(*) AS total_orders,
	COUNT(*)FILTER(
	WHERE order_status ='Cancelled')AS
	cancelled_orders,

	
	ROUND(COUNT(*)FILTER(
	WHERE order_status ='Cancelled')*100.0/NULLIF(COUNT(*),0),2
		
	) AS cancellation_rate_pct


FROM orders
GROUP BY 
	order_channel,
	fulfilment_type;
SELECT * FROM Cancellation_by_Channel_Fulfilment;

-- Total Refund Amount

SELECT
    COUNT(*) AS total_refunded_transactions,
    SUM(amount_refunded_inr) AS total_refund_amount
FROM payments
WHERE payment_status = 'Refunded';

-- Payment Method Distribution
SELECT
    payment_method,
    COUNT(*) AS total_transactions,
    ROUND(
        COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (),
        2
    ) AS transaction_percentage
FROM payments
GROUP BY payment_method
ORDER BY total_transactions DESC;


-- Promotion-wise estimated profit and ROI

-- Promotion-wise estimated profit and ROI

WITH non_promo_baseline AS (
    SELECT
        SUM(net_item_sales_inr)
        / NULLIF(COUNT(DISTINCT order_id), 0) AS baseline_aov
    FROM orders
    WHERE order_status = 'Completed'
      AND promotion_id IS NULL
),

promotion_summary AS (
    SELECT
        promotion_id,
        COUNT(DISTINCT order_id) AS total_orders,
        SUM(net_item_sales_inr) AS net_sales,
        SUM(item_discount_inr) AS promotion_cost
    FROM orders
    WHERE order_status = 'Completed'
      AND promotion_id IS NOT NULL
    GROUP BY promotion_id
),

promotion_metrics AS (
    SELECT
        ps.*,
        b.baseline_aov,
        ps.net_sales / NULLIF(ps.total_orders, 0) AS aov
    FROM promotion_summary ps
    CROSS JOIN non_promo_baseline b
)

SELECT
    p.promotion_name,
    pm.total_orders,
    ROUND(pm.aov, 2) AS aov,

    ROUND(
        (pm.aov - pm.baseline_aov)
        / NULLIF(pm.baseline_aov, 0) * 100, 2
    ) AS aov_increment_pct,

    ROUND(pm.promotion_cost, 2) AS promotion_cost,

    ROUND(
        (pm.aov - pm.baseline_aov) * pm.total_orders, 2
    ) AS estimated_extra_revenue,

    ROUND(
        (pm.aov - pm.baseline_aov) * pm.total_orders
        - pm.promotion_cost, 2
    ) AS estimated_profit,

    ROUND(
        (
            (pm.aov - pm.baseline_aov) * pm.total_orders
            - pm.promotion_cost
        ) / NULLIF(pm.promotion_cost, 0) * 100, 2
    ) AS roi_pct

FROM promotion_metrics pm
JOIN promotions p
    ON pm.promotion_id = p.promotion_id

ORDER BY estimated_profit DESC;


