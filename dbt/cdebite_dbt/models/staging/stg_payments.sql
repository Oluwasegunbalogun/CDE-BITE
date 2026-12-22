SELECT
    payment_id,
    order_id,

    CAST(amount AS DECIMAL(12, 2)) AS amount,
    UPPER(TRIM(currency)) AS currency,

    LOWER(TRIM(payment_method)) AS payment_method,
    LOWER(TRIM(payment_status)) AS payment_status,

    CAST(attempt_number AS INT) AS attempt_number,

    TRIM(provider_txn_ref) AS provider_txn_ref,

    CAST(created_at AS TIMESTAMP) AS created_at,
    CAST(updated_at AS TIMESTAMP) AS updated_at

FROM {{ source('bronze', 'postgres_payments') }}