SELECT
    restaurant_id,
    TRIM(restaurant_name) AS restaurant_name,
    TRIM(street_address) AS street_address,
    UPPER(TRIM(city)) AS city,
    UPPER(TRIM(cuisine_type)) AS cuisine_type,
    CAST(latitude AS DECIMAL(10, 7)) AS latitude,
    CAST(longitude AS DECIMAL(10, 7)) AS longitude,
    CAST(avg_prep_time_mins AS INT) AS avg_prep_time_mins,
    CAST(is_active AS BOOLEAN) AS is_active,
    CAST(created_at AS TIMESTAMP) AS created_at,
    CAST(updated_at AS TIMESTAMP) AS updated_at
FROM {{ source('bronze', 'postgres_restaurants') }}