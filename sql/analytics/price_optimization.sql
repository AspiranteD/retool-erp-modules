-- price_optimization.sql
-- Suggested prices based on sell-through rates, velocity, and competitive data.
-- Used by: Pricing Optimizer module
-- Retool variables: {{ category_filter }}, {{ platform_filter }}, {{ strategy }}

WITH pricing_data AS (
    SELECT
        pi.lpn,
        pi.ai_category                                     AS category,
        pi.condition,
        pi.scraped_price                                   AS retail_price,
        pi.ai_suggested_price,
        l.platform,
        l.sale_price                                       AS current_price,
        l.is_sold,
        l.views_count + COALESCE(l.views_accumulated, 0)   AS views,
        l.favorites_count + COALESCE(l.favorites_accumulated, 0)
                                                           AS favorites,
        l.conversations_count + COALESCE(l.conversations_accumulated, 0)
                                                           AS conversations,
        EXTRACT(DAY FROM (NOW() - l.created_at))           AS days_listed,
        l.sold_at
    FROM physical_item pi
    JOIN listing l ON pi.lpn = l.lpn
    WHERE NOT l.is_banned AND NOT l.is_expired
      AND ({{ category_filter }} = 'all' OR pi.ai_category = {{ category_filter }})
      AND ({{ platform_filter }} = 'all' OR l.platform = {{ platform_filter }})
),
category_benchmarks AS (
    SELECT
        category,
        condition,
        platform,
        AVG(current_price) FILTER (WHERE is_sold)          AS avg_sold_price,
        PERCENTILE_CONT(0.5) WITHIN GROUP (
            ORDER BY current_price
        ) FILTER (WHERE is_sold)                           AS median_sold_price,
        AVG(EXTRACT(DAY FROM (sold_at - NOW() + (days_listed || ' days')::interval)))
            FILTER (WHERE is_sold)                         AS avg_days_to_sell,
        COUNT(*) FILTER (WHERE is_sold)                    AS sold_count,
        COUNT(*) FILTER (WHERE NOT is_sold)                AS unsold_count
    FROM pricing_data
    GROUP BY category, condition, platform
),
suggestions AS (
    SELECT
        pd.lpn,
        pd.category,
        pd.condition,
        pd.platform,
        pd.current_price,
        pd.retail_price,
        pd.ai_suggested_price,
        pd.views,
        pd.favorites,
        pd.days_listed,
        pd.is_sold,
        cb.avg_sold_price,
        cb.median_sold_price,
        cb.avg_days_to_sell                                AS category_avg_days,
        CASE {{ strategy }}
            WHEN 'aggressive' THEN ROUND(
                LEAST(
                    COALESCE(cb.median_sold_price, pd.current_price) * 0.85,
                    pd.current_price * 0.90
                ), 2
            )
            WHEN 'conservative' THEN ROUND(
                GREATEST(
                    COALESCE(cb.avg_sold_price, pd.current_price),
                    pd.current_price
                ), 2
            )
            WHEN 'dynamic' THEN ROUND(
                CASE
                    WHEN pd.days_listed > 30 AND pd.conversations = 0
                        THEN pd.current_price * 0.80
                    WHEN pd.days_listed > 14 AND pd.conversations = 0
                        THEN pd.current_price * 0.90
                    WHEN pd.favorites > 5 AND pd.conversations > 0
                        THEN pd.current_price * 1.05
                    ELSE COALESCE(cb.median_sold_price, pd.current_price)
                END, 2
            )
            ELSE ROUND(COALESCE(
                cb.median_sold_price,
                pd.ai_suggested_price,
                pd.current_price
            ), 2)
        END                                                AS suggested_price
    FROM pricing_data pd
    LEFT JOIN category_benchmarks cb
        ON pd.category = cb.category
       AND pd.condition = cb.condition
       AND pd.platform = cb.platform
    WHERE NOT pd.is_sold
)
SELECT
    lpn,
    category,
    condition,
    platform,
    current_price,
    suggested_price,
    retail_price,
    ROUND(suggested_price - current_price, 2)              AS price_change,
    ROUND(
        (suggested_price - current_price) / NULLIF(current_price, 0) * 100, 1
    )                                                      AS change_pct,
    views,
    favorites,
    days_listed,
    avg_sold_price                                         AS category_avg_price,
    category_avg_days,
    CASE
        WHEN suggested_price < current_price THEN 'DECREASE'
        WHEN suggested_price > current_price THEN 'INCREASE'
        ELSE 'HOLD'
    END                                                    AS action,
    CASE
        WHEN ABS(suggested_price - current_price) / NULLIF(current_price, 0) > 0.15
            THEN 'HIGH'
        WHEN ABS(suggested_price - current_price) / NULLIF(current_price, 0) > 0.05
            THEN 'MEDIUM'
        ELSE 'LOW'
    END                                                    AS confidence
FROM suggestions
ORDER BY ABS(price_change) DESC;
