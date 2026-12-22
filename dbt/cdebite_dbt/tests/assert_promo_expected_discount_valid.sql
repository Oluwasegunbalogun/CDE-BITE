
SELECT *
FROM {{ ref('fct_promo_performance') }}

WHERE
    campaign_discount_type IN ('percentage', 'fixed_amount')

    AND (
        expected_discount_amount IS NULL
        OR expected_discount_amount < 0
    )
