{#
dbt_project/tests/assert_trader_daily_cumul_chain.sql

Each day's cumul_net_pnl must be the previous day's value plus that day's result.
#}

WITH chained AS (
    SELECT
        trader_id,
        trade_date,
        net_pnl_day,
        cumul_net_pnl,
        LAG(cumul_net_pnl) OVER (PARTITION BY trader_id ORDER BY trade_date) AS prev_cumul
    FROM {{ ref('fct_trader_daily') }}
)

SELECT *
FROM chained
WHERE prev_cumul IS NOT NULL
  AND ABS(cumul_net_pnl - (prev_cumul + net_pnl_day)) > 0.001
