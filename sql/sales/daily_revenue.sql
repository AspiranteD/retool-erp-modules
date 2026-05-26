-- daily_revenue.sql
-- Daily revenue aggregation with rolling averages and growth indicators.
-- Used by: Revenue Dashboard module
-- Retool variables: {{ date_from }}, {{ date_to }}, {{ platform_filter }}

WITH daily AS (
    SELECT
        DATE(o.completed_at)                             AS sale_date,
        o.platform,
        COUNT(*)                                         AS orders_count,
        SUM(o.final_price)                               AS gross_revenue,
        SUM(o.shipping_cost)                             AS total_shipping,
        SUM(o.final_price - o.shipping_cost)             AS net_revenue,
        AVG(o.final_price)                               AS avg_order_value
    FROM orders o
    WHERE o.status = 'completed'
      AND o.completed_at BETWEEN {{ date_from }} AND {{ date_to }}
      AND ({{ platform_filter }} = 'all' OR o.platform = {{ platform_filter }})
    GROUP BY DATE(o.completed_at), o.platform
),
with_rolling AS (
    SELECT
        sale_date,
        platform,
        orders_count,
        ROUND(gross_revenue, 2)                          AS gross_revenue,
        ROUND(net_revenue, 2)                            AS net_revenue,
        ROUND(avg_order_value, 2)                        AS avg_order_value,
        ROUND(SUM(gross_revenue) OVER (
            PARTITION BY platform
            ORDER BY sale_date
            ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
        ) / 7, 2)                                        AS rolling_7d_avg,
        ROUND(SUM(gross_revenue) OVER (
            PARTITION BY platform
            ORDER BY sale_date
            ROWS BETWEEN 29 PRECEDING AND CURRENT ROW
        ) / 30, 2)                                       AS rolling_30d_avg,
        SUM(gross_revenue) OVER (
            PARTITION BY platform
            ORDER BY sale_date
        )                                                AS cumulative_revenue,
        LAG(gross_revenue) OVER (
            PARTITION BY platform
            ORDER BY sale_date
        )                                                AS prev_day_revenue
    FROM daily
)
SELECT
    *,
    CASE
        WHEN prev_day_revenue > 0
        THEN ROUND((gross_revenue - prev_day_revenue) / prev_day_revenue * 100, 1)
        ELSE NULL
    END                                                  AS day_over_day_pct
FROM with_rolling
ORDER BY sale_date DESC, platform;
