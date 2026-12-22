SELECT
    shift_id,
    courier_id,

    UPPER(TRIM(city)) AS city,
    LOWER(TRIM(vehicle_type)) AS vehicle_type,

    CAST(shift_start_ts AS TIMESTAMP) AS shift_start_ts,
    CAST(shift_end_ts AS TIMESTAMP) AS shift_end_ts,

    CAST(base_hourly_rate AS DECIMAL(12, 2)) AS base_hourly_rate,
    CAST(COALESCE(peak_bonus_per_order, 0) AS DECIMAL(12, 2))
        AS peak_bonus_per_order,

    CASE
        WHEN peak_bonus_per_order IS NULL THEN 1
        ELSE 0
    END AS peak_bonus_was_missing,

    TRIM(_ab_source_file_url) AS _source_file,
    CAST(_ab_source_file_last_modified AS TIMESTAMP) AS _source_modified_at,

    'EUR' AS currency

FROM {{ source('bronze', 'google_sheets_courier_shifts_incentives') }}