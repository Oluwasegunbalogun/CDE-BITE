
SELECT *
FROM {{ ref('fct_order_economics') }}

WHERE
    approved_refund_amount < 0

    OR pending_refund_amount < 0

    OR (
        approved_refund_amount + pending_refund_amount
        > successful_payment_amount
    )
