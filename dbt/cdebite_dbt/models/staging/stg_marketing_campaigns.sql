SELECT
    campaign_promo_id,

    TRIM(campaign_name) AS campaign_name,
    UPPER(TRIM(promo_code)) AS promo_code,

    LOWER(TRIM(discount_type)) AS discount_type,

    CAST(discount_value AS DECIMAL(12, 2)) AS discount_value,
    CAST(min_order_subtotal AS DECIMAL(12, 2)) AS min_order_subtotal,

    UPPER(TRIM(target_city)) AS target_city,

    CAST(start_date AS DATE) AS start_date,
    CAST(end_date AS DATE) AS end_date,

    TRIM(_ab_source_file_url) AS _source_file,
    CAST(_ab_source_file_last_modified AS TIMESTAMP) AS _source_modified_at,

    'EUR' AS currency

FROM {{ source('bronze', 'google_sheets_marketing_campaigns_promos') }}