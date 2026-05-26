-- category_performance.sql
-- Best performing categories by revenue, margin, sell-through, and velocity.
-- Used by: Category Insights module
-- Retool variables: {{ date_from }}, {{ date_to }}, {{ min_items }}

WITH category_sales AS (
    SELECT
        COALESCE(pi.ai_category, 'Uncategorized')         AS category,
        COUNT(DISTINCT pi.lpn)                            AS total_items,
        COUNT(DISTINCT l.lpn) FILTER (WHERE l.is_sold)    AS sold_items,
        COUNT(DISTINCT l.lpn)
            FILTER (WHERE NOT l.is_sold
                    AND NOT COALESCE(l.is_banned, false)
                    AND NOT COALESCE(l.is_expired, false)) AS active_listings,
        SUM(o.final_price)
            FILTER (WHERE o.status = 'completed')         AS total_revenue,
        AVG(o.final_price)
            FILTER (WHERE o.status = 'completed')         AS avg_sale_price,
        AVG(pi.scraped_price)                             AS avg_retail_price,
        AVG(EXTRACT(DAY FROM (l.sold_at - l.created_at)))
            FILTER (WHERE l.is_sold)                      AS avg_days_to_sell,
        SUM(l.views_count + COALESCE(l.views_accumulated, 0))
                                                          AS total_views,
        SUM(l.favorites_count + COALESCE(l.favorites_accumulated, 0))
                                                          AS total_favorites
    FROM physical_item pi
    LEFT JOIN listing l ON pi.lpn = l.lpn
    LEFT JOIN orders o  ON pi.lpn = o.lpn AND o.status = 'completed'
    WHERE pi.created_at BETWEEN {{ date_from }} AND {{ date_to }}
    GROUP BY COALESCE(pi.ai_category, 'Uncategorized')
    HAVING COUNT(DISTINCT pi.lpn) >= {{ min_items }}
),
with_rankings AS (
    SELECT
        category,
        total_items,
        sold_items,
        active_listings,
        ROUND(COALESCE(total_revenue, 0), 2)               AS total_revenue,
        ROUND(COALESCE(avg_sale_price, 0), 2)              AS avg_sale_price,
        ROUND(COALESCE(avg_retail_price, 0), 2)            AS avg_retail_price,
        ROUND(
            sold_items * 100.0 / NULLIF(total_items, 0), 1
        )                                                  AS sell_through_pct,
        ROUND(COALESCE(avg_days_to_sell, 0), 1)            AS avg_days_to_sell,
        total_views,
        total_favorites,
        CASE
            WHEN avg_retail_price > 0 AND avg_sale_price > 0
            THEN ROUND(
                (avg_sale_price / avg_retail_price) * 100, 1
            )
            ELSE NULL
        END                                                AS price_recovery_pct,
        RANK() OVER (ORDER BY COALESCE(total_revenue, 0) DESC)
                                                           AS revenue_rank,
        RANK() OVER (
            ORDER BY sold_items * 100.0 / NULLIF(total_items, 0) DESC
        )                                                  AS sell_through_rank,
        RANK() OVER (
            ORDER BY COALESCE(avg_days_to_sell, 999) ASC
        )                                                  AS velocity_rank
    FROM category_sales
)
SELECT
    *,
    ROUND(
        (revenue_rank + sell_through_rank + velocity_rank) / 3.0, 1
    )                                                      AS composite_score,
    CASE
        WHEN revenue_rank <= 3 AND sell_through_rank <= 5  THEN 'STAR'
        WHEN sell_through_rank <= 3                        THEN 'HIGH_DEMAND'
        WHEN revenue_rank <= 5                             THEN 'HIGH_VALUE'
        WHEN avg_days_to_sell > 30                         THEN 'SLOW_MOVER'
        ELSE 'STANDARD'
    END                                                    AS category_tier
FROM with_rankings
ORDER BY composite_score ASC;
