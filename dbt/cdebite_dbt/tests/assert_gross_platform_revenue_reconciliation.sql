
SELECT *
FROM {{ ref('fct_order_economics') }}

WHERE
    (
        commission_status = 'complete'
        AND ABS(
            gross_platform_revenue
            - (restaurant_commission + recognised_delivery_fee)
        ) > 0.01
    )

    OR

    (
        commission_status != 'complete'
        AND gross_platform_revenue IS NOT NULL
    )
