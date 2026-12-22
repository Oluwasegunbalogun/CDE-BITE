
SELECT *
FROM {{ ref('fct_promo_performance') }}

WHERE
    within_campaign_dates IS NULL
    OR within_campaign_dates = FALSE
