{#
dbt_project/tests/assert_trader_day_realized_expectancy_usdt_recomputes.sql

expectancy_usdt must follow from the win rate and the average PnL of each side
once the day reaches 5 closed trades, and must never be NULL.
#}

SELECT *
FROM {{ ref('int_trader_day_realized') }}
WHERE expectancy_usdt IS NULL
   OR (closed_trades >= 5 AND ABS(
        expectancy_usdt
        - ((wins::DOUBLE / closed_trades) * avg_win
           - (1 - wins::DOUBLE / closed_trades) * avg_loss)
      ) > 0.000001)