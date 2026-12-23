{#
dbt_project/tests/assert_hourly_pricing_gaps_empty.sql

Every open position must have a close price in every hour it was open.
#}

SELECT * FROM {{ ref('int_hourly_pricing_gaps') }}