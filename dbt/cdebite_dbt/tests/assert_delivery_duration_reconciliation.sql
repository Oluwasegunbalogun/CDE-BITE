
SELECT *
FROM {{ ref('fct_delivery_performance') }}

WHERE
    delivered_at IS NOT NULL
    AND picked_up_at IS NOT NULL

    AND (
        delivery_duration_minutes IS NULL

        OR ABS(
            delivery_duration_minutes
            - (
                UNIX_TIMESTAMP(delivered_at)
                - UNIX_TIMESTAMP(picked_up_at)
            ) / 60.0
        ) > 0.01
    )
