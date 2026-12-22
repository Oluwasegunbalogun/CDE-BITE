WITH ranked_pings AS (

    SELECT
        ping_id,
        courier_id,
        order_id,

        CAST(latitude AS DECIMAL(10, 7)) AS latitude,
        CAST(longitude AS DECIMAL(10, 7)) AS longitude,

        CAST(accuracy_m AS INT) AS accuracy_m,
        CAST(speed_kmh AS DECIMAL(8, 2)) AS speed_kmh,
       CASE
    WHEN CAST(heading_deg AS DECIMAL(6, 2)) = 360.00
        THEN CAST(0 AS DECIMAL(6, 2))
    ELSE CAST(heading_deg AS DECIMAL(6, 2))
END AS heading_deg,
        CAST(battery_pct AS INT) AS battery_pct,

        LOWER(TRIM(courier_status)) AS courier_status,

        CAST(ping_timestamp AS TIMESTAMP) AS ping_timestamp,
        CAST(received_at AS TIMESTAMP) AS received_at,

        TRIM(_ab_source_file_url) AS _source_file,
        CAST(_ab_source_file_last_modified AS TIMESTAMP) AS _source_modified_at,

        ROW_NUMBER() OVER (
            PARTITION BY ping_id
            ORDER BY CAST(received_at AS TIMESTAMP) ASC
        ) AS row_num

    FROM {{ source('bronze', 's3_driver_gps_pings') }}

)

SELECT
    ping_id,
    courier_id,
    order_id,
    latitude,
    longitude,
    accuracy_m,
    speed_kmh,
    heading_deg,
    battery_pct,
    courier_status,
    ping_timestamp,
    received_at,

    YEAR(ping_timestamp) AS ping_year,
    MONTH(ping_timestamp) AS ping_month,
    DAY(ping_timestamp) AS ping_day,

    _source_file,
    _source_modified_at

FROM ranked_pings
WHERE row_num = 1