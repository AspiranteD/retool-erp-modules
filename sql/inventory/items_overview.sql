-- items_overview.sql
-- Main inventory dashboard: joins physical items with listings, truckloads, and enrichment data.
-- Used by: Inventory Overview module
-- Retool variables: {{ available_filter }}, {{ search_term }}, {{ batch_filter }}, {{ page_size }}, {{ page_offset }}

SELECT
    pi.lpn,
    pi.asin,
    pi.amazon_description,
    pi.condition,
    pi.scraped_price,
    pi.available,
    t.id_a2z                                                          AS batch_code,
    t.manifest_date                                                   AS batch_date,
    l.title                                                           AS listing_title,
    l.sale_price                                                      AS listed_price,
    l.views_count + COALESCE(l.views_accumulated, 0)                  AS total_views,
    l.favorites_count + COALESCE(l.favorites_accumulated, 0)          AS total_favorites,
    l.conversations_count + COALESCE(l.conversations_accumulated, 0)  AS total_conversations,
    CASE
        WHEN l.is_sold     THEN 'SOLD'
        WHEN l.is_reserved THEN 'RESERVED'
        WHEN l.is_banned   THEN 'BANNED'
        WHEN l.is_expired  THEN 'EXPIRED'
        WHEN l.lpn IS NOT NULL THEN 'ACTIVE'
        ELSE 'NOT_LISTED'
    END                                                               AS listing_status,
    CASE
        WHEN pi.ai_description IS NOT NULL
             AND pi.ai_category IS NOT NULL
             AND pi.scraped_price IS NOT NULL THEN 'COMPLETE'
        WHEN pi.ai_description IS NOT NULL
             OR pi.ai_category IS NOT NULL   THEN 'PARTIAL'
        ELSE 'PENDING'
    END                                                               AS enrichment_status,
    pi.created_at,
    pi.updated_at
FROM physical_item pi
LEFT JOIN listing l    ON pi.lpn = l.lpn
LEFT JOIN truckloads t ON pi.id_a2z = t.id
WHERE pi.available = {{ available_filter }}
  AND (
      {{ search_term }} = ''
      OR pi.lpn            ILIKE '%' || {{ search_term }} || '%'
      OR pi.asin           ILIKE '%' || {{ search_term }} || '%'
      OR pi.amazon_description ILIKE '%' || {{ search_term }} || '%'
  )
  AND ({{ batch_filter }} = '' OR t.id_a2z = {{ batch_filter }})
ORDER BY pi.updated_at DESC
LIMIT {{ page_size }} OFFSET {{ page_offset }};
