-- margin_analysis.sql
-- Profit margin per item and per batch with detailed cost breakdown.
-- Used by: Margin Analysis module
-- Retool variables: {{ date_from }}, {{ date_to }}, {{ min_margin }}, {{ max_margin }}, {{ group_by }}

WITH item_margins AS (
    SELECT
        o.id                                              AS order_id,
        pi.lpn,
        pi.amazon_description                             AS item_description,
        pi.condition,
        t.id_a2z                                          AS batch_code,
        o.platform,
        o.completed_at                                    AS sale_date,
        o.final_price,
        o.shipping_cost,
        COALESCE(o.platform_fee, 0)                       AS platform_fee,
        COALESCE(o.shipping_label_cost, 0)                AS shipping_label_cost,
        ROUND(
            t.total_cost / NULLIF(
                (SELECT COUNT(*) FROM physical_item pi2 WHERE pi2.id_a2z = t.id), 0
            ), 2
        )                                                 AS acquisition_cost,
        pi.scraped_price                                  AS retail_reference
    FROM orders o
    JOIN physical_item pi ON o.lpn = pi.lpn
    LEFT JOIN truckloads t ON pi.id_a2z = t.id
    WHERE o.status = 'completed'
      AND o.completed_at BETWEEN {{ date_from }} AND {{ date_to }}
),
with_calcs AS (
    SELECT
        *,
        ROUND(
            final_price
            - COALESCE(acquisition_cost, 0)
            - platform_fee
            - shipping_label_cost, 2
        )                                                 AS gross_margin,
        CASE
            WHEN final_price > 0
            THEN ROUND(
                (final_price - COALESCE(acquisition_cost, 0)
                 - platform_fee - shipping_label_cost)
                / final_price * 100, 1
            )
            ELSE 0
        END                                               AS margin_pct
    FROM item_margins
)
SELECT
    CASE {{ group_by }}
        WHEN 'item'     THEN lpn
        WHEN 'batch'    THEN batch_code
        WHEN 'platform' THEN platform
        WHEN 'condition' THEN condition
        ELSE lpn
    END                                                   AS group_key,
    COUNT(*)                                              AS items_sold,
    ROUND(SUM(final_price), 2)                            AS total_revenue,
    ROUND(SUM(COALESCE(acquisition_cost, 0)), 2)          AS total_cogs,
    ROUND(SUM(platform_fee), 2)                           AS total_platform_fees,
    ROUND(SUM(shipping_label_cost), 2)                    AS total_shipping_costs,
    ROUND(SUM(gross_margin), 2)                           AS total_margin,
    ROUND(AVG(margin_pct), 1)                             AS avg_margin_pct,
    ROUND(MIN(margin_pct), 1)                             AS min_margin_pct,
    ROUND(MAX(margin_pct), 1)                             AS max_margin_pct,
    PERCENTILE_CONT(0.5)
        WITHIN GROUP (ORDER BY margin_pct)                AS median_margin_pct
FROM with_calcs
WHERE margin_pct BETWEEN {{ min_margin }} AND {{ max_margin }}
GROUP BY group_key
ORDER BY total_margin DESC;
