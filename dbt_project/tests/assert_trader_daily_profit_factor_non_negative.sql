{#
dbt_project/tests/assert_trader_daily_profit_factor_non_negative.sql

profit_factor is a ratio of two non-negative sums, so it can be zero but never
negative. Zero means the day had no wins at all, which is legitimate.
#}

SELECT * FROM {{ ref('fct_trader_daily') }} WHERE profit_factor < 0
