
WITH orders AS (

    SELECT *
    FROM {{ ref('stg_orders') }}

),

restaurants AS (

    SELECT *
    FROM {{ ref('stg_restaurants') }}

),

couriers AS (

    SELECT *
    FROM {{ ref('stg_couriers') }}

)

SELECT
    -- Order details
    o.order_id,
    o.order_status,
    o.placed_at,
    o.preparing_at,
    o.picked_up_at,
    o.delivered_at,
    o.cancelled_at,

    -- Restaurant details
    o.restaurant_id,
    r.restaurant_name,
    r.city AS restaurant_city,
    r.cuisine_type,
    r.avg_prep_time_mins AS expected_prep_time_minutes,

    -- Courier details
    o.courier_id,
    c.full_name AS courier_name,
    c.city AS courier_city,
    c.vehicle_type,

    -- Order lifecycle metrics
    CASE
        WHEN o.preparing_at IS NOT NULL
        THEN (
            UNIX_TIMESTAMP(o.preparing_at)
            - UNIX_TIMESTAMP(o.placed_at)
        ) / 60.0
        ELSE NULL
    END AS preparation_start_delay_minutes,

    CASE
        WHEN o.preparing_at IS NOT NULL
         AND o.picked_up_at IS NOT NULL
        THEN (
            UNIX_TIMESTAMP(o.picked_up_at)
            - UNIX_TIMESTAMP(o.preparing_at)
        ) / 60.0
        ELSE NULL
    END AS preparation_to_pickup_minutes,

    CASE
        WHEN o.picked_up_at IS NOT NULL
         AND o.delivered_at IS NOT NULL
        THEN (
            UNIX_TIMESTAMP(o.delivered_at)
            - UNIX_TIMESTAMP(o.picked_up_at)
        ) / 60.0
        ELSE NULL
    END AS delivery_duration_minutes,

    CASE
        WHEN o.delivered_at IS NOT NULL
        THEN (
            UNIX_TIMESTAMP(o.delivered_at)
            - UNIX_TIMESTAMP(o.placed_at)
        ) / 60.0
        ELSE NULL
    END AS total_fulfilment_minutes,

    -- Delivery outcome
    CASE
        WHEN o.order_status = 'delivered' THEN TRUE
        ELSE FALSE
    END AS is_delivered,

    CASE
        WHEN o.order_status = 'cancelled' THEN TRUE
        ELSE FALSE
    END AS is_cancelled,

    CASE
        WHEN o.order_status = 'delivered' THEN 'completed'
        WHEN o.order_status = 'cancelled' THEN 'cancelled'
        WHEN o.order_status = 'picked_up' THEN 'in_transit'
        WHEN o.order_status = 'preparing' THEN 'preparing'
        WHEN o.order_status = 'placed' THEN 'awaiting_preparation'
        ELSE 'unknown'
    END AS delivery_outcome,

    -- Delivery and restaurant coordinates
    o.delivery_latitude,
    o.delivery_longitude,
    r.latitude AS restaurant_latitude,
    r.longitude AS restaurant_longitude,

    -- Straight-line distance using the Haversine formula
    CASE
        WHEN r.latitude IS NOT NULL
         AND r.longitude IS NOT NULL
         AND o.delivery_latitude IS NOT NULL
         AND o.delivery_longitude IS NOT NULL
        THEN
            6371 * 2 * ASIN(
                SQRT(
                    POWER(
                        SIN(
                            RADIANS(
                                o.delivery_latitude - r.latitude
                            ) / 2
                        ),
                        2
                    )
                    +
                    COS(RADIANS(r.latitude))
                    * COS(RADIANS(o.delivery_latitude))
                    * POWER(
                        SIN(
                            RADIANS(
                                o.delivery_longitude - r.longitude
                            ) / 2
                        ),
                        2
                    )
                )
            )
        ELSE NULL
    END AS estimated_distance_km

FROM orders o

LEFT JOIN restaurants r
    ON o.restaurant_id = r.restaurant_id

LEFT JOIN couriers c
    ON o.courier_id = c.courier_id