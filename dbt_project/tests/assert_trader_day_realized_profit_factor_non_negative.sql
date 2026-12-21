{#
dbt_project/tests/assert_trader_day_realized_profit_factor_non_negative.sql

profit_factor is a ratio of two non-negative sums, so it can be zero but never
negative. Zero means the day had no wins at all, which is legitimate.
#}

SELECT * FROM {{ ref('int_trader_day_realized') }} WHERE profit_factor < 0
