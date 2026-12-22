
{{ config(severity='warn') }}

SELECT *
FROM {{ ref('fct_promo_performance') }}

WHERE discount_matches_campaign_rule = FALSE
