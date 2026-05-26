-- active_orders.sql
-- Active orders across all platforms with buyer details and item info.
-- Used by: Order Management module
-- Retool variables: {{ platform_filter }}, {{ status_filter }}, {{ search_term }}

SELECT
    o.id                                              AS order_id,
    o.platform,
    o.external_order_id,
    o.buyer_username,
    o.buyer_name,
    o.status,
    o.created_at                                      AS order_date,
    pi.lpn,
    pi.amazon_description                             AS item_description,
    l.title                                           AS listing_title,
    l.sale_price,
    o.shipping_cost,
    o.final_price,
    o.tracking_number,
    o.shipping_method,
    EXTRACT(EPOCH FROM (NOW() - o.created_at)) / 3600 AS hours_since_order,
    CASE
        WHEN o.status = 'pending'   AND EXTRACT(EPOCH FROM (NOW() - o.created_at)) / 3600 > 48
            THEN 'URGENT'
        WHEN o.status = 'pending'   AND EXTRACT(EPOCH FROM (NOW() - o.created_at)) / 3600 > 24
            THEN 'WARNING'
        ELSE 'NORMAL'
    END                                               AS urgency_level,
    o.notes
FROM orders o
JOIN physical_item pi ON o.lpn = pi.lpn
LEFT JOIN listing l   ON pi.lpn = l.lpn
WHERE o.status NOT IN ('completed', 'cancelled', 'refunded')
  AND ({{ platform_filter }} = 'all' OR o.platform = {{ platform_filter }})
  AND ({{ status_filter }}   = 'all' OR o.status   = {{ status_filter }})
  AND (
      {{ search_term }} = ''
      OR o.buyer_username       ILIKE '%' || {{ search_term }} || '%'
      OR o.external_order_id    ILIKE '%' || {{ search_term }} || '%'
      OR pi.lpn                 ILIKE '%' || {{ search_term }} || '%'
  )
ORDER BY
    CASE o.status
        WHEN 'pending'    THEN 1
        WHEN 'confirmed'  THEN 2
        WHEN 'shipped'    THEN 3
        ELSE 4
    END,
    o.created_at ASC;
