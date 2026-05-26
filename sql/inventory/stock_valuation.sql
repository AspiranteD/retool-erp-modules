-- stock_valuation.sql
-- Calculates total stock value using multiple valuation methods.
-- Used by: Financial Overview module
-- Retool variables: {{ valuation_method }}, {{ batch_filter }}

WITH item_values AS (
    SELECT
        pi.lpn,
        pi.asin,
        pi.condition,
        t.id_a2z                                          AS batch_code,
        t.total_cost                                      AS batch_total_cost,
        COUNT(*) OVER (PARTITION BY t.id)                 AS batch_item_count,
        pi.scraped_price,
        pi.ai_suggested_price,
        l.sale_price                                      AS listed_price,
        ROUND(t.total_cost / NULLIF(
            COUNT(*) OVER (PARTITION BY t.id), 0
        ), 2)                                             AS acquisition_cost
    FROM physical_item pi
    LEFT JOIN truckloads t ON pi.id_a2z = t.id
    LEFT JOIN listing l    ON pi.lpn = l.lpn AND NOT l.is_sold
    WHERE pi.available = true
      AND ({{ batch_filter }} = '' OR t.id_a2z = {{ batch_filter }})
),
valuations AS (
    SELECT
        lpn,
        asin,
        condition,
        batch_code,
        acquisition_cost,
        scraped_price,
        ai_suggested_price,
        listed_price,
        CASE {{ valuation_method }}
            WHEN 'cost'      THEN acquisition_cost
            WHEN 'retail'    THEN scraped_price
            WHEN 'suggested' THEN ai_suggested_price
            WHEN 'listed'    THEN listed_price
            WHEN 'conservative' THEN LEAST(
                COALESCE(acquisition_cost, 999999),
                COALESCE(scraped_price, 999999),
                COALESCE(ai_suggested_price, 999999),
                COALESCE(listed_price, 999999)
            )
            ELSE COALESCE(listed_price, ai_suggested_price,
                          scraped_price, acquisition_cost, 0)
        END                                               AS unit_value
    FROM item_values
)
SELECT
    COUNT(*)                                              AS total_items,
    ROUND(SUM(unit_value), 2)                             AS total_stock_value,
    ROUND(AVG(unit_value), 2)                             AS avg_item_value,
    ROUND(PERCENTILE_CONT(0.5)
        WITHIN GROUP (ORDER BY unit_value), 2)            AS median_item_value,
    ROUND(MIN(unit_value), 2)                             AS min_item_value,
    ROUND(MAX(unit_value), 2)                             AS max_item_value,
    ROUND(SUM(acquisition_cost), 2)                       AS total_acquisition_cost,
    ROUND(SUM(unit_value) - SUM(COALESCE(acquisition_cost, 0)), 2)
                                                          AS unrealized_gain,
    COUNT(*) FILTER (WHERE unit_value > 50)               AS high_value_items,
    COUNT(*) FILTER (WHERE unit_value BETWEEN 10 AND 50)  AS mid_value_items,
    COUNT(*) FILTER (WHERE unit_value < 10)               AS low_value_items
FROM valuations;
