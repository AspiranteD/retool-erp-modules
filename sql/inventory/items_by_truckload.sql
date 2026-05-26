-- items_by_truckload.sql
-- Groups inventory items by truckload/batch for batch-level analysis.
-- Used by: Batch Analysis module
-- Retool variables: {{ date_from }}, {{ date_to }}

WITH batch_stats AS (
    SELECT
        t.id_a2z                                       AS batch_code,
        t.manifest_date,
        t.total_cost                                   AS batch_cost,
        COUNT(pi.lpn)                                  AS total_items,
        COUNT(pi.lpn) FILTER (WHERE pi.available)      AS available_items,
        COUNT(l.lpn)  FILTER (WHERE l.is_sold)         AS sold_items,
        COUNT(l.lpn)  FILTER (WHERE l.lpn IS NOT NULL
                                AND NOT l.is_sold)     AS listed_items,
        COALESCE(SUM(pi.scraped_price), 0)             AS total_retail_value,
        COALESCE(SUM(l.sale_price)
            FILTER (WHERE l.is_sold), 0)               AS total_revenue
    FROM truckloads t
    LEFT JOIN physical_item pi ON pi.id_a2z = t.id
    LEFT JOIN listing l        ON pi.lpn = l.lpn
    WHERE t.manifest_date BETWEEN {{ date_from }} AND {{ date_to }}
    GROUP BY t.id_a2z, t.manifest_date, t.total_cost
)
SELECT
    batch_code,
    manifest_date,
    batch_cost,
    total_items,
    available_items,
    sold_items,
    listed_items,
    total_items - available_items - sold_items         AS unlisted_unavailable,
    total_retail_value,
    total_revenue,
    CASE
        WHEN batch_cost > 0
        THEN ROUND((total_revenue / batch_cost - 1) * 100, 1)
        ELSE 0
    END                                                AS roi_pct,
    CASE
        WHEN total_items > 0
        THEN ROUND(sold_items::numeric / total_items * 100, 1)
        ELSE 0
    END                                                AS sell_through_pct,
    ROUND(batch_cost / NULLIF(total_items, 0), 2)      AS cost_per_item
FROM batch_stats
ORDER BY manifest_date DESC;
