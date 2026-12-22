
SELECT *
FROM {{ ref('fct_order_economics') }}

WHERE
    (
        commission_status = 'complete'
        AND restaurant_commission IS NULL
    )

    OR

    (
        commission_status = 'missing_rate'
        AND restaurant_commission IS NOT NULL
    )

    OR

    (
        commission_status = 'not_applicable'
        AND restaurant_commission IS NOT NULL
    )

    OR

    (
        restaurant_commission < 0
    )
