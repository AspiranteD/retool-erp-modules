-- pending_shipments.sql
-- Orders confirmed but not yet shipped, sorted by urgency.
-- Used by: Shipping Queue module
-- Retool variables: {{ platform_filter }}, {{ sort_by }}

WITH shipment_queue AS (
    SELECT
        o.id                                            AS order_id,
        o.platform,
        o.external_order_id,
        o.buyer_username,
        o.buyer_name,
        o.buyer_address,
        o.buyer_city,
        o.buyer_postal_code,
        pi.lpn,
        pi.amazon_description                           AS item_description,
        pi.condition,
        l.sale_price,
        o.shipping_cost,
        o.shipping_method,
        o.created_at                                    AS order_date,
        o.confirmed_at,
        NOW() - o.confirmed_at                          AS time_since_confirmation,
        EXTRACT(EPOCH FROM (NOW() - o.confirmed_at)) / 3600
                                                        AS hours_waiting,
        ROW_NUMBER() OVER (
            PARTITION BY o.platform
            ORDER BY o.confirmed_at ASC
        )                                               AS platform_queue_position
    FROM orders o
    JOIN physical_item pi ON o.lpn = pi.lpn
    LEFT JOIN listing l   ON pi.lpn = l.lpn
    WHERE o.status IN ('confirmed', 'pending')
      AND o.tracking_number IS NULL
)
SELECT
    *,
    CASE
        WHEN hours_waiting > 72 THEN 'CRITICAL'
        WHEN hours_waiting > 48 THEN 'URGENT'
        WHEN hours_waiting > 24 THEN 'WARNING'
        ELSE 'NORMAL'
    END                                                 AS urgency,
    CASE
        WHEN hours_waiting > 48
        THEN 'Ship ASAP — platform SLA at risk'
        WHEN hours_waiting > 24
        THEN 'Ship today if possible'
        ELSE 'Within SLA window'
    END                                                 AS action_note
FROM shipment_queue
WHERE ({{ platform_filter }} = 'all' OR platform = {{ platform_filter }})
ORDER BY
    CASE {{ sort_by }}
        WHEN 'urgency'  THEN hours_waiting
        WHEN 'platform' THEN platform_queue_position
        ELSE hours_waiting
    END DESC;
