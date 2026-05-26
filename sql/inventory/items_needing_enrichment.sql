-- items_needing_enrichment.sql
-- Finds items missing AI-generated data (description, category, suggested price).
-- Used by: Enrichment Pipeline module
-- Retool variables: {{ enrichment_type }}, {{ batch_filter }}, {{ limit }}

WITH enrichment_gaps AS (
    SELECT
        pi.lpn,
        pi.asin,
        pi.amazon_description,
        pi.condition,
        pi.scraped_price,
        t.id_a2z                                     AS batch_code,
        pi.ai_description IS NULL                    AS needs_description,
        pi.ai_category IS NULL                       AS needs_category,
        pi.scraped_price IS NULL                     AS needs_price_scrape,
        pi.ai_suggested_price IS NULL                AS needs_suggested_price,
        pi.created_at
    FROM physical_item pi
    LEFT JOIN truckloads t ON pi.id_a2z = t.id
    WHERE pi.available = true
)
SELECT
    lpn,
    asin,
    amazon_description,
    condition,
    scraped_price,
    batch_code,
    needs_description,
    needs_category,
    needs_price_scrape,
    needs_suggested_price,
    (needs_description::int + needs_category::int
     + needs_price_scrape::int + needs_suggested_price::int) AS missing_fields_count,
    created_at
FROM enrichment_gaps
WHERE
    CASE {{ enrichment_type }}
        WHEN 'description'    THEN needs_description
        WHEN 'category'       THEN needs_category
        WHEN 'price_scrape'   THEN needs_price_scrape
        WHEN 'suggested_price' THEN needs_suggested_price
        ELSE (needs_description OR needs_category
              OR needs_price_scrape OR needs_suggested_price)
    END
    AND ({{ batch_filter }} = '' OR batch_code = {{ batch_filter }})
ORDER BY missing_fields_count DESC, created_at ASC
LIMIT {{ limit }};
