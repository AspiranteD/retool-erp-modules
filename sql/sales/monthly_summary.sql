-- monthly_summary.sql
-- Monthly P&L summary with revenue, costs, margins, and YoY comparison.
-- Used by: Financial Overview module
-- Retool variables: {{ year_filter }}

WITH monthly_revenue AS (
    SELECT
        DATE_TRUNC('month', o.completed_at)::date       AS month,
        COUNT(*)                                         AS orders_count,
        SUM(o.final_price)                               AS gross_revenue,
        SUM(o.shipping_cost)                             AS shipping_revenue,
        SUM(o.final_price - o.shipping_cost)             AS product_revenue
    FROM orders o
    WHERE o.status = 'completed'
      AND EXTRACT(YEAR FROM o.completed_at) = {{ year_filter }}
    GROUP BY DATE_TRUNC('month', o.completed_at)
),
monthly_costs AS (
    SELECT
        DATE_TRUNC('month', o.completed_at)::date       AS month,
        SUM(
            t.total_cost / NULLIF(
                (SELECT COUNT(*) FROM physical_item pi2 WHERE pi2.id_a2z = t.id), 0
            )
        )                                                AS acquisition_costs,
        SUM(o.platform_fee)                              AS platform_fees,
        SUM(o.shipping_label_cost)                       AS shipping_costs
    FROM orders o
    JOIN physical_item pi ON o.lpn = pi.lpn
    LEFT JOIN truckloads t ON pi.id_a2z = t.id
    WHERE o.status = 'completed'
      AND EXTRACT(YEAR FROM o.completed_at) = {{ year_filter }}
    GROUP BY DATE_TRUNC('month', o.completed_at)
),
combined AS (
    SELECT
        r.month,
        r.orders_count,
        ROUND(r.gross_revenue, 2)                        AS gross_revenue,
        ROUND(r.product_revenue, 2)                      AS product_revenue,
        ROUND(COALESCE(c.acquisition_costs, 0), 2)       AS cogs,
        ROUND(COALESCE(c.platform_fees, 0), 2)           AS platform_fees,
        ROUND(COALESCE(c.shipping_costs, 0), 2)          AS shipping_costs,
        ROUND(
            COALESCE(c.acquisition_costs, 0)
            + COALESCE(c.platform_fees, 0)
            + COALESCE(c.shipping_costs, 0), 2
        )                                                AS total_costs,
        ROUND(
            r.gross_revenue
            - COALESCE(c.acquisition_costs, 0)
            - COALESCE(c.platform_fees, 0)
            - COALESCE(c.shipping_costs, 0), 2
        )                                                AS net_profit
    FROM monthly_revenue r
    LEFT JOIN monthly_costs c ON r.month = c.month
)
SELECT
    TO_CHAR(month, 'YYYY-MM')                            AS month_label,
    month,
    orders_count,
    gross_revenue,
    cogs,
    platform_fees,
    shipping_costs,
    total_costs,
    net_profit,
    CASE
        WHEN gross_revenue > 0
        THEN ROUND(net_profit / gross_revenue * 100, 1)
        ELSE 0
    END                                                  AS net_margin_pct,
    SUM(gross_revenue) OVER (ORDER BY month)             AS ytd_revenue,
    SUM(net_profit) OVER (ORDER BY month)                AS ytd_profit,
    LAG(gross_revenue) OVER (ORDER BY month)             AS prev_month_revenue,
    CASE
        WHEN LAG(gross_revenue) OVER (ORDER BY month) > 0
        THEN ROUND(
            (gross_revenue - LAG(gross_revenue) OVER (ORDER BY month))
            / LAG(gross_revenue) OVER (ORDER BY month) * 100, 1
        )
        ELSE NULL
    END                                                  AS mom_growth_pct
FROM combined
ORDER BY month;
