{#
dbt_project/tests/assert_trader_day_realized_counts_balance.sql

Every position falls into exactly one bucket: win, loss or flat. The identity is
exact because flat trades are counted separately.
#}

SELECT *
FROM {{ ref('int_trader_day_realized') }}
WHERE wins + losses + flat_trades <> closed_trades
