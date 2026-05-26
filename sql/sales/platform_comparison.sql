-- platform_comparison.sql
-- Revenue and performance comparison across selling platforms.
-- Used by: Platform Analytics module
-- Retool variables: {{ date_from }}, {{ date_to }}

WITH platform_metrics AS (
    SELECT
        o.platform,
        COUNT(*)                                          AS total_orders,
        COUNT(*) FILTER (WHERE o.status = 'completed')    AS completed_orders,
        COUNT(*) FILTER (WHERE o.status = 'cancelled')    AS cancelled_orders,
        COUNT(*) FILTER (WHERE o.status = 'refunded')     AS refunded_orders,
        SUM(o.final_price)
            FILTER (WHERE o.status = 'completed')         AS gross_revenue,
        SUM(o.final_price - COALESCE(o.platform_fee, 0)
            - COALESCE(o.shipping_label_cost, 0))
            FILTER (WHERE o.status = 'completed')         AS net_revenue,
        AVG(o.final_price)
            FILTER (WHERE o.status = 'completed')         AS avg_order_value,
        SUM(COALESCE(o.platform_fee, 0))
            FILTER (WHERE o.status = 'completed')         AS total_fees,
        AVG(EXTRACT(EPOCH FROM (o.completed_at - o.created_at)) / 86400)
            FILTER (WHERE o.status = 'completed')         AS avg_days_to_complete,
        MIN(o.created_at)                                 AS first_order,
        MAX(o.completed_at)                               AS last_completed
    FROM orders o
    WHERE o.created_at BETWEEN {{ date_from }} AND {{ date_to }}
    GROUP BY o.platform
),
listing_metrics AS (
    SELECT
        l.platform,
        COUNT(*)                                          AS total_listings,
        COUNT(*) FILTER (WHERE l.is_sold)                 AS sold_listings,
        AVG(l.views_count + COALESCE(l.views_accumulated, 0))
                                                          AS avg_views,
        AVG(l.favorites_count + COALESCE(l.favorites_accumulated, 0))
                                                          AS avg_favorites,
        AVG(l.conversations_count + COALESCE(l.conversations_accumulated, 0))
                                                          AS avg_conversations
    FROM listing l
    WHERE l.created_at BETWEEN {{ date_from }} AND {{ date_to }}
    GROUP BY l.platform
)
SELECT
    pm.platform,
    pm.total_orders,
    pm.completed_orders,
    pm.cancelled_orders,
    pm.refunded_orders,
    ROUND(pm.gross_revenue, 2)                            AS gross_revenue,
    ROUND(pm.net_revenue, 2)                              AS net_revenue,
    ROUND(pm.total_fees, 2)                               AS total_fees,
    ROUND(pm.avg_order_value, 2)                          AS avg_order_value,
    ROUND(pm.avg_days_to_complete, 1)                     AS avg_days_to_complete,
    ROUND(
        pm.completed_orders * 100.0
        / NULLIF(pm.total_orders, 0), 1
    )                                                     AS completion_rate,
    ROUND(
        pm.cancelled_orders * 100.0
        / NULLIF(pm.total_orders, 0), 1
    )                                                     AS cancellation_rate,
    ROUND(
        pm.gross_revenue * 100.0
        / NULLIF(SUM(pm.gross_revenue) OVER (), 0), 1
    )                                                     AS revenue_share_pct,
    COALESCE(lm.total_listings, 0)                        AS total_listings,
    ROUND(COALESCE(lm.avg_views, 0), 0)                   AS avg_views_per_listing,
    ROUND(COALESCE(lm.avg_favorites, 0), 1)               AS avg_favorites_per_listing,
    ROUND(
        COALESCE(lm.sold_listings, 0) * 100.0
        / NULLIF(COALESCE(lm.total_listings, 0), 0), 1
    )                                                     AS sell_through_rate
FROM platform_metrics pm
LEFT JOIN listing_metrics lm ON pm.platform = lm.platform
ORDER BY gross_revenue DESC;
