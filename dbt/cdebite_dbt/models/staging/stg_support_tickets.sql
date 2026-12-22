SELECT
    ticket_id,

    LOWER(
        REPLACE(TRIM(order_id), '#', '')
    ) AS order_id,

    LOWER(TRIM(reason)) AS refund_reason,
    LOWER(TRIM(status)) AS refund_status,

    CAST(refund_amount AS DECIMAL(12, 2)) AS refund_amount,

    CAST(created_at AS TIMESTAMP) AS created_at,

    TRIM(_ab_source_file_url) AS _source_file,
    CAST(_ab_source_file_last_modified AS TIMESTAMP) AS _source_modified_at,

    'EUR' AS currency

FROM {{ source('bronze', 'google_sheets_support_refunds_disputes') }}