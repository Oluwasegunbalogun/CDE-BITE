SELECT
    contract_id,
    restaurant_id,
    TRIM(restaurant_name) AS restaurant_name,

    CAST(commission_pct AS DECIMAL(5, 2)) / 100
        AS commission_rate,

    CAST(onboarding_fee AS DECIMAL(12, 2)) AS onboarding_fee,

    CAST(effective_from AS DATE) AS effective_from,

    CASE
        WHEN CAST(effective_to AS DATE) = DATE '2099-12-31'
            THEN NULL
        ELSE CAST(effective_to AS DATE)
    END AS effective_to,

    CASE
        WHEN CAST(effective_to AS DATE) = DATE '2099-12-31'
            THEN TRUE
        ELSE FALSE
    END AS is_current,

    CASE
        WHEN commission_pct IS NULL THEN TRUE
        ELSE FALSE
    END AS commission_rate_was_missing,

    TRIM(_ab_source_file_url) AS _source_file,
    CAST(_ab_source_file_last_modified AS TIMESTAMP) AS _source_modified_at,

    'EUR' AS currency

FROM {{ source('bronze', 'google_sheets_restaurant_commission_contracts') }}