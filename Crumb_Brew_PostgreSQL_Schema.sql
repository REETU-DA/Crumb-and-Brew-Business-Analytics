-- Crumb & Brew synthetic F&B dataset — PostgreSQL starter schema
-- Fictional data only. Create an empty database, then run this script.
-- CSVs in the companion ZIP have headers matching these table definitions.

CREATE TABLE outlets (
    outlet_id VARCHAR(10) PRIMARY KEY,
    outlet_name VARCHAR(100) NOT NULL,
    city VARCHAR(60) NOT NULL,
    area VARCHAR(80) NOT NULL,
    opening_date DATE NOT NULL,
    seating_capacity INTEGER NOT NULL CHECK (seating_capacity >= 0),
    operating_hours VARCHAR(20) NOT NULL
);

CREATE TABLE employees (
    employee_id VARCHAR(10) PRIMARY KEY,
    outlet_id VARCHAR(10) NOT NULL REFERENCES outlets(outlet_id),
    employee_name VARCHAR(60) NOT NULL,
    role VARCHAR(40) NOT NULL,
    join_date DATE NOT NULL,
    employment_status VARCHAR(20) NOT NULL,
    monthly_salary_inr NUMERIC(12,2) NOT NULL CHECK (monthly_salary_inr >= 0)
);

CREATE TABLE customers (
    customer_id VARCHAR(12) PRIMARY KEY,
    signup_date DATE NOT NULL,
    home_city VARCHAR(60) NOT NULL,
    loyalty_tier VARCHAR(20) NOT NULL,
    marketing_opt_in BOOLEAN NOT NULL
);

CREATE TABLE ingredients (
    ingredient_id VARCHAR(10) PRIMARY KEY,
    ingredient_name VARCHAR(80) NOT NULL,
    base_unit VARCHAR(8) NOT NULL,
    unit_cost_inr NUMERIC(12,4) NOT NULL CHECK (unit_cost_inr >= 0),
    preferred_storage VARCHAR(20) NOT NULL,
    reorder_lead_days INTEGER NOT NULL CHECK (reorder_lead_days >= 0),
    active_flag BOOLEAN NOT NULL
);

CREATE TABLE products (
    product_id VARCHAR(10) PRIMARY KEY,
    product_name VARCHAR(100) NOT NULL,
    category VARCHAR(40) NOT NULL,
    variant VARCHAR(30) NOT NULL,
    base_price_inr NUMERIC(12,2) NOT NULL CHECK (base_price_inr >= 0),
    standard_ingredient_cost_inr NUMERIC(12,2) NOT NULL CHECK (standard_ingredient_cost_inr >= 0),
    launch_date DATE NOT NULL,
    retire_date DATE,
    active_flag BOOLEAN NOT NULL,
    CHECK (retire_date IS NULL OR retire_date >= launch_date)
);

CREATE TABLE promotions (
    promotion_id VARCHAR(10) PRIMARY KEY,
    promotion_name VARCHAR(80) NOT NULL,
    promotion_type VARCHAR(20) NOT NULL,
    discount_rate_pct NUMERIC(5,2) NOT NULL CHECK (discount_rate_pct >= 0 AND discount_rate_pct <= 100),
    max_discount_inr NUMERIC(12,2) NOT NULL CHECK (max_discount_inr >= 0),
    minimum_order_inr NUMERIC(12,2) NOT NULL CHECK (minimum_order_inr >= 0),
    start_date DATE NOT NULL,
    end_date DATE NOT NULL,
    eligible_channel VARCHAR(20) NOT NULL,
    CHECK (end_date >= start_date)
);

CREATE TABLE product_recipes (
    recipe_line_id VARCHAR(12) PRIMARY KEY,
    product_id VARCHAR(10) NOT NULL REFERENCES products(product_id),
    ingredient_id VARCHAR(10) NOT NULL REFERENCES ingredients(ingredient_id),
    qty_per_unit NUMERIC(14,4) NOT NULL CHECK (qty_per_unit > 0),
    base_unit VARCHAR(8) NOT NULL,
    effective_from DATE NOT NULL,
    effective_to DATE,
    CHECK (effective_to IS NULL OR effective_to >= effective_from)
);

CREATE TABLE orders (
    order_id VARCHAR(12) PRIMARY KEY,
    order_timestamp TIMESTAMP NOT NULL,
    outlet_id VARCHAR(10) NOT NULL REFERENCES outlets(outlet_id),
    employee_id VARCHAR(10) NOT NULL REFERENCES employees(employee_id),
    customer_id VARCHAR(12) REFERENCES customers(customer_id),
    promotion_id VARCHAR(10) REFERENCES promotions(promotion_id),
    order_channel VARCHAR(20) NOT NULL CHECK (order_channel IN ('POS','Own_App','Aggregator')),
    fulfilment_type VARCHAR(20) NOT NULL CHECK (fulfilment_type IN ('Dine_In','Takeaway','Delivery')),
    order_status VARCHAR(20) NOT NULL CHECK (order_status IN ('Completed','Cancelled','Refunded')),
    gross_item_sales_inr NUMERIC(12,2) NOT NULL CHECK (gross_item_sales_inr >= 0),
    item_discount_inr NUMERIC(12,2) NOT NULL CHECK (item_discount_inr >= 0),
    net_item_sales_inr NUMERIC(12,2) NOT NULL CHECK (net_item_sales_inr >= 0),
    delivery_fee_inr NUMERIC(12,2) NOT NULL CHECK (delivery_fee_inr >= 0),
    packaging_fee_inr NUMERIC(12,2) NOT NULL CHECK (packaging_fee_inr >= 0),
    order_total_inr NUMERIC(12,2) NOT NULL CHECK (order_total_inr >= 0),
    CHECK (net_item_sales_inr = gross_item_sales_inr - item_discount_inr),
    CHECK (order_total_inr = net_item_sales_inr + delivery_fee_inr + packaging_fee_inr),
    CHECK ((fulfilment_type = 'Delivery') OR delivery_fee_inr = 0),
    CHECK ((fulfilment_type <> 'Dine_In') OR packaging_fee_inr = 0),
    CHECK ((order_channel <> 'Aggregator') OR fulfilment_type = 'Delivery')
);

CREATE TABLE order_items (
    order_item_id VARCHAR(14) PRIMARY KEY,
    order_id VARCHAR(12) NOT NULL REFERENCES orders(order_id),
    product_id VARCHAR(10) NOT NULL REFERENCES products(product_id),
    quantity INTEGER NOT NULL CHECK (quantity > 0),
    unit_list_price_inr NUMERIC(12,2) NOT NULL CHECK (unit_list_price_inr >= 0),
    line_gross_amount_inr NUMERIC(12,2) NOT NULL CHECK (line_gross_amount_inr >= 0),
    line_discount_amount_inr NUMERIC(12,2) NOT NULL CHECK (line_discount_amount_inr >= 0),
    line_net_amount_inr NUMERIC(12,2) NOT NULL CHECK (line_net_amount_inr >= 0),
    CHECK (line_gross_amount_inr = quantity * unit_list_price_inr),
    CHECK (line_net_amount_inr = line_gross_amount_inr - line_discount_amount_inr)
);

CREATE TABLE payments (
    payment_id VARCHAR(12) PRIMARY KEY,
    order_id VARCHAR(12) NOT NULL UNIQUE REFERENCES orders(order_id),
    payment_timestamp TIMESTAMP NOT NULL,
    payment_method VARCHAR(30) NOT NULL,
    payment_status VARCHAR(20) NOT NULL CHECK (payment_status IN ('Captured','Voided','Refunded')),
    amount_collected_inr NUMERIC(12,2) NOT NULL CHECK (amount_collected_inr >= 0),
    amount_refunded_inr NUMERIC(12,2) NOT NULL CHECK (amount_refunded_inr >= 0),
    CHECK (amount_refunded_inr <= amount_collected_inr)
);

CREATE TABLE inventory_monthly (
    inventory_month DATE NOT NULL,
    outlet_id VARCHAR(10) NOT NULL REFERENCES outlets(outlet_id),
    ingredient_id VARCHAR(10) NOT NULL REFERENCES ingredients(ingredient_id),
    opening_qty NUMERIC(14,3) NOT NULL CHECK (opening_qty >= 0),
    received_qty NUMERIC(14,3) NOT NULL CHECK (received_qty >= 0),
    recipe_consumption_qty NUMERIC(14,3) NOT NULL CHECK (recipe_consumption_qty >= 0),
    wastage_qty NUMERIC(14,3) NOT NULL CHECK (wastage_qty >= 0),
    adjustment_qty NUMERIC(14,3) NOT NULL,
    closing_qty NUMERIC(14,3) NOT NULL CHECK (closing_qty >= 0),
    base_unit VARCHAR(8) NOT NULL,
    unit_cost_inr NUMERIC(12,4) NOT NULL CHECK (unit_cost_inr >= 0),
    recipe_consumption_cost_inr NUMERIC(12,2) NOT NULL CHECK (recipe_consumption_cost_inr >= 0),
    received_stock_cost_inr NUMERIC(12,2) NOT NULL CHECK (received_stock_cost_inr >= 0),
    PRIMARY KEY (inventory_month, outlet_id, ingredient_id),
    CHECK (ABS(closing_qty - (opening_qty + received_qty - recipe_consumption_qty - wastage_qty + adjustment_qty)) < 0.001)
);

-- Helpful starter indexes for common analysis filters and joins.
CREATE INDEX idx_orders_timestamp ON orders(order_timestamp);
CREATE INDEX idx_orders_outlet_timestamp ON orders(outlet_id, order_timestamp);
CREATE INDEX idx_orders_channel_status ON orders(order_channel, order_status);
CREATE INDEX idx_order_items_product ON order_items(product_id);
CREATE INDEX idx_inventory_month_outlet ON inventory_monthly(inventory_month, outlet_id);

-- Cross-row checks that cannot be expressed as ordinary CHECK constraints:
-- 1) Orders must reconcile to order_items totals.
-- 2) Payment status and amount must agree with orders.order_status and orders.order_total_inr.
-- 3) Employee outlet must equal orders outlet.
-- 4) Customer signup and promotion validity dates must be <= / contain order date.
-- See QA_Checks sheet for the generated dataset's validation outcome.
