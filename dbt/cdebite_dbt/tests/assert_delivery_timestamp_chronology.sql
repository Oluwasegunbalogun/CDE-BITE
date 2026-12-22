
SELECT *
FROM {{ ref('fct_delivery_performance') }}

WHERE
    preparing_at < placed_at

    OR picked_up_at < preparing_at

    OR delivered_at < picked_up_at
