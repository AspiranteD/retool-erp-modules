-- orders_by_status.sql
-- Order status breakdown with counts and revenue per status/platform.
-- Used by: Order Management module (status cards)
-- Retool variables: {{ date_from }}, {{ date_to }}

WITH order_counts AS (
    SELECT
        o.status,
        o.platform,
        COUNT(*)                                AS order_count,
        COALESCE(SUM(o.final_price), 0)         AS total_revenue,
        COALESCE(AVG(o.final_price), 0)         AS avg_order_value,
        MIN(o.created_at)                       AS oldest_order,
        MAX(o.created_at)                       AS newest_order
    FROM orders o
    WHERE o.created_at BETWEEN {{ date_from }} AND {{ date_to }}
    GROUP BY o.status, o.platform
),
status_summary AS (
    SELECT
        status,
        SUM(order_count)                        AS total_orders,
        SUM(total_revenue)                      AS total_revenue,
        ROUND(AVG(avg_order_value), 2)          AS avg_order_value,
        MIN(oldest_order)                       AS oldest_order,
        json_object_agg(platform, order_count)  AS platform_breakdown
    FROM order_counts
    GROUP BY status
)
SELECT
    status,
    total_orders,
    ROUND(total_revenue, 2)                     AS total_revenue,
    avg_order_value,
    oldest_order,
    CASE
        WHEN status IN ('pending', 'confirmed')
        THEN EXTRACT(EPOCH FROM (NOW() - oldest_order)) / 3600
        ELSE NULL
    END                                         AS oldest_hours_waiting,
    platform_breakdown,
    ROUND(
        total_orders * 100.0 /
        NULLIF(SUM(total_orders) OVER (), 0), 1
    )                                           AS pct_of_total
FROM status_summary
ORDER BY
    CASE status
        WHEN 'pending'    THEN 1
        WHEN 'confirmed'  THEN 2
        WHEN 'shipped'    THEN 3
        WHEN 'delivered'  THEN 4
        WHEN 'completed'  THEN 5
        WHEN 'cancelled'  THEN 6
        WHEN 'refunded'   THEN 7
        ELSE 8
    END;
