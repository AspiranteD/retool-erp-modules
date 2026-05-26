-- enrichment_progress.sql
-- AI enrichment pipeline status: tracks description generation, categorization, and pricing.
-- Used by: Enrichment Dashboard module
-- Retool variables: {{ batch_filter }}, {{ date_from }}, {{ date_to }}

WITH enrichment_status AS (
    SELECT
        pi.lpn,
        t.id_a2z                                          AS batch_code,
        pi.ai_description IS NOT NULL                     AS has_ai_description,
        pi.ai_category IS NOT NULL                        AS has_ai_category,
        pi.ai_suggested_price IS NOT NULL                 AS has_ai_price,
        pi.scraped_price IS NOT NULL                      AS has_scraped_price,
        pi.ai_enrichment_at,
        pi.created_at
    FROM physical_item pi
    LEFT JOIN truckloads t ON pi.id_a2z = t.id
    WHERE pi.available = true
      AND pi.created_at BETWEEN {{ date_from }} AND {{ date_to }}
      AND ({{ batch_filter }} = '' OR t.id_a2z = {{ batch_filter }})
),
batch_progress AS (
    SELECT
        COALESCE(batch_code, 'NO_BATCH')                  AS batch_code,
        COUNT(*)                                          AS total_items,
        COUNT(*) FILTER (WHERE has_ai_description)        AS with_description,
        COUNT(*) FILTER (WHERE has_ai_category)           AS with_category,
        COUNT(*) FILTER (WHERE has_ai_price)              AS with_ai_price,
        COUNT(*) FILTER (WHERE has_scraped_price)         AS with_scraped_price,
        COUNT(*) FILTER (WHERE has_ai_description
                           AND has_ai_category
                           AND has_ai_price)              AS fully_enriched,
        MAX(ai_enrichment_at)                             AS last_enrichment_at
    FROM enrichment_status
    GROUP BY COALESCE(batch_code, 'NO_BATCH')
)
SELECT
    batch_code,
    total_items,
    fully_enriched,
    total_items - fully_enriched                           AS remaining,
    with_description,
    with_category,
    with_ai_price,
    with_scraped_price,
    ROUND(fully_enriched * 100.0 / NULLIF(total_items, 0), 1)
                                                          AS completion_pct,
    ROUND(with_description * 100.0 / NULLIF(total_items, 0), 1)
                                                          AS description_pct,
    ROUND(with_category * 100.0 / NULLIF(total_items, 0), 1)
                                                          AS category_pct,
    ROUND(with_ai_price * 100.0 / NULLIF(total_items, 0), 1)
                                                          AS ai_price_pct,
    ROUND(with_scraped_price * 100.0 / NULLIF(total_items, 0), 1)
                                                          AS scraped_price_pct,
    last_enrichment_at,
    CASE
        WHEN fully_enriched = total_items THEN 'COMPLETE'
        WHEN fully_enriched > 0           THEN 'IN_PROGRESS'
        ELSE 'NOT_STARTED'
    END                                                   AS pipeline_status
FROM batch_progress
ORDER BY
    CASE
        WHEN fully_enriched = total_items THEN 2
        ELSE 1
    END,
    completion_pct ASC;
