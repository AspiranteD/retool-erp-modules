-- scraping_status.sql
-- Items needing Amazon data scraping, with retry tracking and error history.
-- Used by: Scraping Pipeline module
-- Retool variables: {{ scrape_status }}, {{ batch_filter }}, {{ limit }}

WITH scrape_queue AS (
    SELECT
        pi.lpn,
        pi.asin,
        pi.amazon_description,
        pi.scraped_price,
        pi.scrape_attempts,
        pi.last_scrape_at,
        pi.scrape_error,
        t.id_a2z                                         AS batch_code,
        CASE
            WHEN pi.scraped_price IS NOT NULL
                 AND pi.amazon_description IS NOT NULL    THEN 'COMPLETE'
            WHEN pi.scrape_error IS NOT NULL              THEN 'ERROR'
            WHEN pi.scrape_attempts > 0
                 AND pi.scraped_price IS NULL             THEN 'RETRY_NEEDED'
            WHEN pi.asin IS NOT NULL
                 AND pi.scraped_price IS NULL             THEN 'PENDING'
            WHEN pi.asin IS NULL                          THEN 'NO_ASIN'
            ELSE 'UNKNOWN'
        END                                              AS scrape_status,
        CASE
            WHEN pi.last_scrape_at IS NOT NULL
            THEN EXTRACT(EPOCH FROM (NOW() - pi.last_scrape_at)) / 3600
            ELSE NULL
        END                                              AS hours_since_last_scrape,
        pi.created_at
    FROM physical_item pi
    LEFT JOIN truckloads t ON pi.id_a2z = t.id
    WHERE pi.available = true
)
SELECT
    lpn,
    asin,
    amazon_description,
    scraped_price,
    scrape_attempts,
    last_scrape_at,
    scrape_error,
    batch_code,
    scrape_status,
    hours_since_last_scrape,
    CASE
        WHEN scrape_status = 'ERROR' AND scrape_attempts >= 3 THEN 'MANUAL_REVIEW'
        WHEN scrape_status = 'ERROR'                          THEN 'AUTO_RETRY'
        WHEN scrape_status = 'RETRY_NEEDED'                   THEN 'AUTO_RETRY'
        WHEN scrape_status = 'PENDING'                        THEN 'QUEUE'
        ELSE 'NONE'
    END                                                  AS recommended_action,
    created_at
FROM scrape_queue
WHERE ({{ scrape_status }} = 'all' OR scrape_status = {{ scrape_status }})
  AND ({{ batch_filter }} = '' OR batch_code = {{ batch_filter }})
ORDER BY
    CASE scrape_status
        WHEN 'PENDING'       THEN 1
        WHEN 'RETRY_NEEDED'  THEN 2
        WHEN 'ERROR'         THEN 3
        WHEN 'NO_ASIN'       THEN 4
        WHEN 'COMPLETE'      THEN 5
        ELSE 6
    END,
    created_at ASC
LIMIT {{ limit }};
