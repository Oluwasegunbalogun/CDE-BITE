SELECT
    event_id,
    session_id,
    user_id,

    LOWER(TRIM(event_name)) AS event_name,
    LOWER(TRIM(device_platform)) AS device_platform,
    TRIM(app_version) AS app_version,

    UPPER(TRIM(city)) AS event_city,

    CAST(event_timestamp AS TIMESTAMP) AS event_timestamp,
    CAST(ingested_at AS TIMESTAMP) AS ingested_at,

    YEAR(CAST(event_timestamp AS TIMESTAMP)) AS event_year,
    MONTH(CAST(event_timestamp AS TIMESTAMP)) AS event_month,
    DAY(CAST(event_timestamp AS TIMESTAMP)) AS event_day,

    event_properties,

    TRIM(_ab_source_file_url) AS _source_file,
    CAST(_ab_source_file_last_modified AS TIMESTAMP) AS _source_modified_at

FROM {{ source('bronze', 's3_app_events') }}