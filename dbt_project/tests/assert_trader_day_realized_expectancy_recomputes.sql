{#
dbt_project/tests/assert_trader_day_realized_expectancy_recomputes.sql

expectancy_roi must follow from the win rate and the average ROI of each side.
#}

SELECT *
FROM {{ ref('int_trader_day_realized') }}
WHERE ABS(
        expectancy_roi
        - ((wins::DOUBLE / closed_trades) * avg_win_roi
           - (1 - wins::DOUBLE / closed_trades) * avg_loss_roi)
      ) > 0.000001 OR expectancy_roi IS NULL
