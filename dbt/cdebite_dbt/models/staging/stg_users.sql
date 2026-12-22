SELECT
    user_id,
    TRIM(full_name) AS full_name,
    LOWER(TRIM(email)) AS email,
    TRIM(phone_number) AS phone_number,
   UPPER(TRIM(city)) AS city,
    LOWER(TRIM(account_status)) AS account_status,
    CAST(signup_at AS TIMESTAMP) AS signup_at,
    CAST(updated_at AS TIMESTAMP) AS updated_at
FROM {{ source('bronze', 'postgres_users') }}