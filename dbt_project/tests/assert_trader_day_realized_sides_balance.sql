{#
dbt_project/tests/assert_trader_day_realized_sides_balance.sql

Long and short trades must partition closed_trades
#}

SELECT *
FROM {{ ref('int_trader_day_realized') }}
WHERE long_trades + short_trades <> closed_trades
