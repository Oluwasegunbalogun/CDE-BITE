
SELECT *
FROM {{ ref('fct_order_economics') }}

WHERE ABS(
    total_amount
    - (subtotal_amount + delivery_fee - discount_amount)
) > 0.01
