-- conversion_funnel.sql
-- Conversion funnel: listed → viewed → favorited → messaged → sold.
-- Used by: Funnel Analytics module
-- Retool variables: {{ platform_filter }}, {{ date_from }}, {{ date_to }}, {{ category_filter }}

WITH funnel_data AS (
    SELECT
        l.platform,
        pi.ai_category                                    AS category,
        COUNT(*)                                          AS listed,
        COUNT(*) FILTER (WHERE
            (l.views_count + COALESCE(l.views_accumulated, 0)) > 0
        )                                                 AS viewed,
        COUNT(*) FILTER (WHERE
            (l.favorites_count + COALESCE(l.favorites_accumulated, 0)) > 0
        )                                                 AS favorited,
        COUNT(*) FILTER (WHERE
            (l.conversations_count + COALESCE(l.conversations_accumulated, 0)) > 0
        )                                                 AS messaged,
        COUNT(*) FILTER (WHERE l.is_reserved)             AS reserved,
        COUNT(*) FILTER (WHERE l.is_sold)                 AS sold
    FROM listing l
    JOIN physical_item pi ON l.lpn = pi.lpn
    WHERE l.created_at BETWEEN {{ date_from }} AND {{ date_to }}
      AND ({{ platform_filter }} = 'all' OR l.platform = {{ platform_filter }})
      AND ({{ category_filter }} = 'all' OR pi.ai_category = {{ category_filter }})
    GROUP BY l.platform, pi.ai_category
)
SELECT
    platform,
    category,
    listed,
    viewed,
    favorited,
    messaged,
    reserved,
    sold,
    ROUND(viewed     * 100.0 / NULLIF(listed, 0), 1)     AS listed_to_viewed_pct,
    ROUND(favorited  * 100.0 / NULLIF(viewed, 0), 1)     AS viewed_to_fav_pct,
    ROUND(messaged   * 100.0 / NULLIF(viewed, 0), 1)     AS viewed_to_msg_pct,
    ROUND(sold       * 100.0 / NULLIF(messaged, 0), 1)   AS msg_to_sold_pct,
    ROUND(sold       * 100.0 / NULLIF(listed, 0), 1)     AS overall_conversion_pct,
    RANK() OVER (
        PARTITION BY platform
        ORDER BY sold * 100.0 / NULLIF(listed, 0) DESC
    )                                                     AS conversion_rank
FROM funnel_data
WHERE listed > 0
ORDER BY overall_conversion_pct DESC;
