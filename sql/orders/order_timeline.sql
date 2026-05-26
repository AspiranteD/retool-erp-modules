-- order_timeline.sql
-- Full lifecycle timeline for a specific order showing all state transitions.
-- Used by: Order Detail modal
-- Retool variables: {{ order_id }}

WITH timeline_events AS (
    -- Order created
    SELECT
        o.id                    AS order_id,
        'created'               AS event_type,
        'Order placed'          AS event_label,
        o.created_at            AS event_time,
        o.platform || ' — ' || o.buyer_username AS event_detail
    FROM orders o
    WHERE o.id = {{ order_id }}

    UNION ALL

    -- Order confirmed
    SELECT
        o.id,
        'confirmed',
        'Order confirmed',
        o.confirmed_at,
        'Payment verified'
    FROM orders o
    WHERE o.id = {{ order_id }} AND o.confirmed_at IS NOT NULL

    UNION ALL

    -- Shipped
    SELECT
        o.id,
        'shipped',
        'Package shipped',
        o.shipped_at,
        o.shipping_method || ' — ' || COALESCE(o.tracking_number, 'No tracking')
    FROM orders o
    WHERE o.id = {{ order_id }} AND o.shipped_at IS NOT NULL

    UNION ALL

    -- Delivered
    SELECT
        o.id,
        'delivered',
        'Package delivered',
        o.delivered_at,
        'Confirmed by carrier'
    FROM orders o
    WHERE o.id = {{ order_id }} AND o.delivered_at IS NOT NULL

    UNION ALL

    -- Completed
    SELECT
        o.id,
        'completed',
        'Order completed',
        o.completed_at,
        'Final price: €' || o.final_price::text
    FROM orders o
    WHERE o.id = {{ order_id }} AND o.completed_at IS NOT NULL

    UNION ALL

    -- Cancelled / Refunded
    SELECT
        o.id,
        CASE WHEN o.status = 'refunded' THEN 'refunded' ELSE 'cancelled' END,
        CASE WHEN o.status = 'refunded' THEN 'Order refunded' ELSE 'Order cancelled' END,
        o.cancelled_at,
        COALESCE(o.cancellation_reason, 'No reason provided')
    FROM orders o
    WHERE o.id = {{ order_id }}
      AND o.cancelled_at IS NOT NULL
),
enriched_timeline AS (
    SELECT
        *,
        LAG(event_time) OVER (ORDER BY event_time)    AS prev_event_time,
        event_time - LAG(event_time) OVER (ORDER BY event_time) AS time_since_prev,
        ROW_NUMBER() OVER (ORDER BY event_time)        AS step_number
    FROM timeline_events
)
SELECT
    step_number,
    event_type,
    event_label,
    event_time,
    event_detail,
    time_since_prev,
    EXTRACT(EPOCH FROM time_since_prev) / 3600         AS hours_between_steps
FROM enriched_timeline
ORDER BY event_time ASC;
