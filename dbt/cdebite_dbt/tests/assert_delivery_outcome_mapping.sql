
SELECT *
FROM {{ ref('fct_delivery_performance') }}

WHERE
    (
        order_status = 'delivered'
        AND delivery_outcome != 'completed'
    )

    OR

    (
        order_status = 'cancelled'
        AND delivery_outcome != 'cancelled'
    )

    OR

    (
        order_status = 'picked_up'
        AND delivery_outcome != 'in_transit'
    )

    OR

    (
        order_status = 'preparing'
        AND delivery_outcome != 'preparing'
    )

    OR

    (
        order_status = 'placed'
        AND delivery_outcome != 'awaiting_preparation'
    )
