SELECT
    courier_id,

    TRIM(full_name) AS full_name,
    TRIM(phone_number) AS phone_number,

    UPPER(TRIM(city)) AS city,
    LOWER(TRIM(vehicle_type)) AS vehicle_type,

    CAST(created_at AS TIMESTAMP) AS created_at

FROM {{ source('bronze', 'postgres_couriers') }}