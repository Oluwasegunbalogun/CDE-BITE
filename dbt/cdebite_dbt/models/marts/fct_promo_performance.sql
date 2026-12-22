
WITH orders AS (

    SELECT *
    FROM {{ ref('stg_orders') }}
    WHERE promo_code IS NOT NULL

),

campaigns AS (

    SELECT *
    FROM {{ ref('stg_marketing_campaigns') }}

),

users AS (

    SELECT
        user_id,
        city AS customer_city
    FROM {{ ref('stg_users') }}

),

restaurants AS (

    SELECT
        restaurant_id,
        city AS restaurant_city
    FROM {{ ref('stg_restaurants') }}

)

SELECT
    -- Order identifiers and status
    o.order_id,
    o.user_id,
    o.restaurant_id,
    o.promo_code,
    o.order_status,
    o.placed_at,
    o.currency,

    -- Campaign details
    c.campaign_promo_id,
    c.campaign_name,
    c.discount_type AS campaign_discount_type,
    c.discount_value AS campaign_discount_value,
    c.min_order_subtotal,
    c.target_city,
    c.start_date AS campaign_start_date,
    c.end_date AS campaign_end_date,

    -- Customer and restaurant location
    u.customer_city,
    r.restaurant_city,

    CASE
        WHEN c.target_city = 'ALL' THEN 'unrestricted'
        WHEN u.customer_city = c.target_city THEN 'match'
        WHEN u.customer_city IS NULL THEN 'unknown'
        ELSE 'mismatch'
    END AS customer_city_eligibility,

    -- Order financial details
    o.subtotal_amount,
    o.discount_amount AS actual_discount_amount,
    o.delivery_fee,
    o.total_amount,

    -- Campaign eligibility diagnostics
    CASE
        WHEN o.subtotal_amount >= c.min_order_subtotal
        THEN TRUE
        ELSE FALSE
    END AS meets_minimum_subtotal,

    CASE
        WHEN TO_DATE(o.placed_at)
             BETWEEN c.start_date AND c.end_date
        THEN TRUE
        ELSE FALSE
    END AS within_campaign_dates,

    -- Published rule comparison
    CASE
        WHEN c.discount_type = 'percentage'
        THEN o.subtotal_amount * c.discount_value / 100

        WHEN c.discount_type = 'fixed_amount'
        THEN c.discount_value

        ELSE NULL
    END AS expected_discount_amount,

    CASE
        WHEN ABS(
            o.discount_amount -
            CASE
                WHEN c.discount_type = 'percentage'
                THEN o.subtotal_amount * c.discount_value / 100

                WHEN c.discount_type = 'fixed_amount'
                THEN c.discount_value

                ELSE NULL
            END
        ) <= 0.01
        THEN TRUE
        ELSE FALSE
    END AS discount_matches_campaign_rule,

    -- Order outcomes
    CASE
        WHEN o.order_status = 'delivered' THEN TRUE
        ELSE FALSE
    END AS is_delivered,

    CASE
        WHEN o.order_status = 'cancelled' THEN TRUE
        ELSE FALSE
    END AS is_cancelled,

    CASE
        WHEN o.order_status IN ('placed', 'preparing', 'picked_up')
        THEN TRUE
        ELSE FALSE
    END AS is_in_progress

FROM orders o

INNER JOIN campaigns c
    ON o.promo_code = c.promo_code

LEFT JOIN users u
    ON o.user_id = u.user_id

LEFT JOIN restaurants r
    ON o.restaurant_id = r.restaurant_id
