
SELECT *
FROM {{ ref('fct_delivery_performance') }}

WHERE
    estimated_distance_km < 0

    OR (
        restaurant_latitude IS NOT NULL
        AND restaurant_longitude IS NOT NULL
        AND delivery_latitude IS NOT NULL
        AND delivery_longitude IS NOT NULL
        AND estimated_distance_km IS NULL
    )

    OR (
        (
            restaurant_latitude IS NULL
            OR restaurant_longitude IS NULL
            OR delivery_latitude IS NULL
            OR delivery_longitude IS NULL
        )
        AND estimated_distance_km IS NOT NULL
    )
