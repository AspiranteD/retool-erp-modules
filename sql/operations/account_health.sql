-- account_health.sql
-- Platform account health: tracks listing bans, response time, and seller metrics.
-- Used by: Account Health module
-- Retool variables: {{ days_lookback }}

WITH recent_activity AS (
    SELECT
        l.platform,
        COUNT(*)                                          AS total_listings,
        COUNT(*) FILTER (WHERE l.is_banned)               AS banned_listings,
        COUNT(*) FILTER (WHERE l.is_expired)              AS expired_listings,
        COUNT(*) FILTER (WHERE l.is_sold)                 AS sold_listings,
        COUNT(*) FILTER (WHERE NOT l.is_sold
                           AND NOT l.is_banned
                           AND NOT l.is_expired)          AS active_listings,
        AVG(l.views_count + COALESCE(l.views_accumulated, 0))
                                                          AS avg_views,
        MAX(l.created_at)                                 AS last_listing_date
    FROM listing l
    WHERE l.created_at >= NOW() - ({{ days_lookback }} || ' days')::interval
    GROUP BY l.platform
),
order_health AS (
    SELECT
        o.platform,
        COUNT(*)                                          AS total_orders,
        COUNT(*) FILTER (WHERE o.status = 'completed')    AS completed_orders,
        COUNT(*) FILTER (WHERE o.status = 'cancelled')    AS cancelled_orders,
        COUNT(*) FILTER (WHERE o.status = 'refunded')     AS refunded_orders,
        AVG(EXTRACT(EPOCH FROM (o.shipped_at - o.confirmed_at)) / 3600)
            FILTER (WHERE o.shipped_at IS NOT NULL
                    AND o.confirmed_at IS NOT NULL)       AS avg_ship_hours,
        AVG(EXTRACT(EPOCH FROM (o.completed_at - o.created_at)) / 86400)
            FILTER (WHERE o.status = 'completed')         AS avg_completion_days
    FROM orders o
    WHERE o.created_at >= NOW() - ({{ days_lookback }} || ' days')::interval
    GROUP BY o.platform
)
SELECT
    COALESCE(ra.platform, oh.platform)                    AS platform,
    COALESCE(ra.total_listings, 0)                        AS total_listings,
    COALESCE(ra.active_listings, 0)                       AS active_listings,
    COALESCE(ra.banned_listings, 0)                       AS banned_listings,
    COALESCE(ra.expired_listings, 0)                      AS expired_listings,
    CASE
        WHEN COALESCE(ra.total_listings, 0) > 0
        THEN ROUND(
            ra.banned_listings * 100.0 / ra.total_listings, 1
        )
        ELSE 0
    END                                                   AS ban_rate_pct,
    COALESCE(oh.total_orders, 0)                          AS total_orders,
    COALESCE(oh.completed_orders, 0)                      AS completed_orders,
    COALESCE(oh.cancelled_orders, 0)                      AS cancelled_orders,
    ROUND(COALESCE(oh.avg_ship_hours, 0), 1)              AS avg_ship_hours,
    ROUND(COALESCE(oh.avg_completion_days, 0), 1)         AS avg_completion_days,
    CASE
        WHEN COALESCE(oh.total_orders, 0) > 0
        THEN ROUND(
            oh.cancelled_orders * 100.0 / oh.total_orders, 1
        )
        ELSE 0
    END                                                   AS cancellation_rate_pct,
    CASE
        WHEN COALESCE(ra.banned_listings, 0) * 100.0
             / NULLIF(ra.total_listings, 0) > 10          THEN 'AT_RISK'
        WHEN COALESCE(oh.cancelled_orders, 0) * 100.0
             / NULLIF(oh.total_orders, 0) > 15            THEN 'AT_RISK'
        WHEN COALESCE(oh.avg_ship_hours, 0) > 48          THEN 'WARNING'
        WHEN COALESCE(ra.banned_listings, 0) > 0          THEN 'WARNING'
        ELSE 'HEALTHY'
    END                                                   AS health_status,
    ra.last_listing_date
FROM recent_activity ra
FULL OUTER JOIN order_health oh ON ra.platform = oh.platform
ORDER BY
    CASE
        WHEN COALESCE(ra.banned_listings, 0) * 100.0
             / NULLIF(ra.total_listings, 0) > 10 THEN 1
        ELSE 2
    END,
    platform;
