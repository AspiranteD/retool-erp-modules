-- listings_performance.sql
-- Engagement metrics per listing: views, favorites, conversations, and conversion rates.
-- Used by: Listing Performance module
-- Retool variables: {{ platform_filter }}, {{ min_views }}, {{ sort_by }}, {{ date_from }}, {{ date_to }}

WITH listing_engagement AS (
    SELECT
        l.id                                              AS listing_id,
        l.lpn,
        l.platform,
        l.title,
        l.sale_price,
        l.is_sold,
        l.is_reserved,
        l.is_banned,
        l.is_expired,
        l.views_count + COALESCE(l.views_accumulated, 0)  AS total_views,
        l.favorites_count + COALESCE(l.favorites_accumulated, 0)
                                                          AS total_favorites,
        l.conversations_count + COALESCE(l.conversations_accumulated, 0)
                                                          AS total_conversations,
        l.created_at                                      AS listed_at,
        l.sold_at,
        EXTRACT(DAY FROM (COALESCE(l.sold_at, NOW()) - l.created_at))
                                                          AS days_listed,
        pi.amazon_description,
        pi.condition,
        pi.scraped_price                                  AS retail_price
    FROM listing l
    JOIN physical_item pi ON l.lpn = pi.lpn
    WHERE l.created_at BETWEEN {{ date_from }} AND {{ date_to }}
      AND ({{ platform_filter }} = 'all' OR l.platform = {{ platform_filter }})
),
with_rates AS (
    SELECT
        *,
        CASE
            WHEN total_views > 0
            THEN ROUND(total_favorites * 100.0 / total_views, 1)
            ELSE 0
        END                                               AS fav_rate,
        CASE
            WHEN total_views > 0
            THEN ROUND(total_conversations * 100.0 / total_views, 1)
            ELSE 0
        END                                               AS conversation_rate,
        CASE
            WHEN days_listed > 0
            THEN ROUND(total_views::numeric / days_listed, 1)
            ELSE total_views
        END                                               AS views_per_day,
        CASE
            WHEN retail_price > 0 AND sale_price > 0
            THEN ROUND((1 - sale_price / retail_price) * 100, 0)
            ELSE NULL
        END                                               AS discount_pct,
        NTILE(4) OVER (ORDER BY total_views DESC)         AS views_quartile
    FROM listing_engagement
    WHERE total_views >= {{ min_views }}
)
SELECT
    *,
    CASE views_quartile
        WHEN 1 THEN 'TOP 25%'
        WHEN 2 THEN 'ABOVE AVG'
        WHEN 3 THEN 'BELOW AVG'
        WHEN 4 THEN 'BOTTOM 25%'
    END                                                   AS performance_tier
FROM with_rates
ORDER BY
    CASE {{ sort_by }}
        WHEN 'views'         THEN total_views
        WHEN 'favorites'     THEN total_favorites
        WHEN 'conversations' THEN total_conversations
        WHEN 'fav_rate'      THEN fav_rate
        WHEN 'views_per_day' THEN views_per_day
        ELSE total_views
    END DESC;
