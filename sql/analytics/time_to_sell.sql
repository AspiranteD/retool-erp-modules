-- time_to_sell.sql
-- Average days from listing to sale, segmented by category, price range, and platform.
-- Used by: Sales Velocity module
-- Retool variables: {{ platform_filter }}, {{ date_from }}, {{ date_to }}

WITH sold_items AS (
    SELECT
        l.lpn,
        l.platform,
        l.title,
        l.sale_price,
        pi.condition,
        pi.ai_category                                    AS category,
        l.created_at                                      AS listed_at,
        l.sold_at,
        EXTRACT(DAY FROM (l.sold_at - l.created_at))      AS days_to_sell,
        CASE
            WHEN l.sale_price < 10  THEN '€0-10'
            WHEN l.sale_price < 25  THEN '€10-25'
            WHEN l.sale_price < 50  THEN '€25-50'
            WHEN l.sale_price < 100 THEN '€50-100'
            ELSE '€100+'
        END                                               AS price_range
    FROM listing l
    JOIN physical_item pi ON l.lpn = pi.lpn
    WHERE l.is_sold = true
      AND l.sold_at IS NOT NULL
      AND l.sold_at BETWEEN {{ date_from }} AND {{ date_to }}
      AND ({{ platform_filter }} = 'all' OR l.platform = {{ platform_filter }})
),
stats_by_segment AS (
    SELECT
        platform,
        COALESCE(category, 'Uncategorized')               AS category,
        price_range,
        condition,
        COUNT(*)                                          AS items_sold,
        ROUND(AVG(days_to_sell), 1)                       AS avg_days,
        ROUND(
            PERCENTILE_CONT(0.5)
            WITHIN GROUP (ORDER BY days_to_sell), 1
        )                                                 AS median_days,
        MIN(days_to_sell)                                  AS min_days,
        MAX(days_to_sell)                                  AS max_days,
        ROUND(STDDEV(days_to_sell), 1)                    AS stddev_days,
        ROUND(AVG(sale_price), 2)                         AS avg_sale_price,
        PERCENTILE_CONT(0.25)
            WITHIN GROUP (ORDER BY days_to_sell)           AS p25_days,
        PERCENTILE_CONT(0.75)
            WITHIN GROUP (ORDER BY days_to_sell)           AS p75_days
    FROM sold_items
    GROUP BY platform, COALESCE(category, 'Uncategorized'),
             price_range, condition
    HAVING COUNT(*) >= 3
)
SELECT
    *,
    NTILE(5) OVER (ORDER BY avg_days ASC)                 AS velocity_quintile,
    CASE
        WHEN avg_days <= 3  THEN 'FAST_MOVER'
        WHEN avg_days <= 7  THEN 'NORMAL'
        WHEN avg_days <= 14 THEN 'SLOW'
        WHEN avg_days <= 30 THEN 'VERY_SLOW'
        ELSE 'STALE'
    END                                                   AS velocity_label
FROM stats_by_segment
ORDER BY avg_days ASC;
