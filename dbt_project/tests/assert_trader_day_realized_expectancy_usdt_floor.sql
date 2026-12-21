{#
dbt_project/tests/assert_trader_day_realized_expectancy_usdt_floor.sql

expectancy_usdt must be zero below 5 closed trades and may differ above it.
#}

SELECT *
FROM {{ ref('int_trader_day_realized') }}
WHERE (closed_trades < 5 AND expectancy_usdt <> 0)
