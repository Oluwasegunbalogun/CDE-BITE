WITH orders AS (
    SELECT *
    FROM {{ ref('stg_orders') }}
),

commission_contracts AS (
    SELECT *
    FROM {{ ref('stg_restaurant_commission_contracts') }}
),

payment_totals AS (
    SELECT
        order_id,
        SUM(amount) AS successful_payment_amount
    FROM {{ ref('stg_payments') }}
    WHERE payment_status = 'succeeded'
    GROUP BY order_id
),

refund_totals AS (
    SELECT
        order_id,
        SUM(
            CASE
                WHEN refund_status = 'approved' THEN refund_amount
                ELSE 0
            END
        ) AS approved_refund_amount,
        SUM(
            CASE
                WHEN refund_status = 'pending' THEN refund_amount
                ELSE 0
            END
        ) AS pending_refund_amount
    FROM {{ ref('stg_support_tickets') }}
    GROUP BY order_id
)

SELECT
    o.*,
    c.contract_id,
    c.commission_rate,
        CASE
        WHEN o.order_status != 'delivered'
            THEN 'not_applicable'
        WHEN c.commission_rate IS NULL
            THEN 'missing_rate'
        ELSE 'complete'
    END AS commission_status,

    CASE
        WHEN o.order_status = 'delivered'
         AND c.commission_rate IS NOT NULL
        THEN o.subtotal_amount * c.commission_rate
        ELSE NULL
    END AS restaurant_commission,
        CASE
        WHEN o.order_status = 'delivered'
         AND c.commission_rate IS NOT NULL
        THEN
            (o.subtotal_amount * c.commission_rate)
            + o.delivery_fee
        ELSE NULL
    END AS gross_platform_revenue,

    p.successful_payment_amount,
        COALESCE(r.approved_refund_amount, 0) AS approved_refund_amount,
    COALESCE(r.pending_refund_amount, 0) AS pending_refund_amount,
        CASE
        WHEN o.order_status = 'delivered'
        THEN o.delivery_fee
        ELSE 0
    END AS recognised_delivery_fee,

    CASE
        WHEN o.order_status = 'delivered'
        THEN o.subtotal_amount
        ELSE 0
    END AS delivered_subtotal,

    CASE
        WHEN o.order_status = 'delivered'
        THEN o.discount_amount
        ELSE 0
    END AS delivered_discount,
        CASE
        WHEN o.order_status = 'delivered'
         AND o.picked_up_at IS NOT NULL
         AND o.delivered_at IS NOT NULL
        THEN
            (UNIX_TIMESTAMP(o.delivered_at)
             - UNIX_TIMESTAMP(o.picked_up_at)) / 60.0
        ELSE NULL
    END AS delivery_duration_minutes

FROM orders o

LEFT JOIN commission_contracts c
    ON o.restaurant_id = c.restaurant_id
   AND TO_DATE(o.placed_at) >= c.effective_from
   AND (
       c.effective_to IS NULL
       OR TO_DATE(o.placed_at) <= c.effective_to
   )

LEFT JOIN payment_totals p
    ON o.order_id = p.order_id
    LEFT JOIN refund_totals r
    ON o.order_id = r.order_id