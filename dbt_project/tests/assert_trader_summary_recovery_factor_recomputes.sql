{#
dbt_project/tests/assert_trader_summary_recovery_factor_recomputes.sql

recovery_factor must fall out of net_pnl_total and max_drawdown.
#}

SELECT *
FROM {{ ref('fct_trader_summary') }}
WHERE max_drawdown IS NOT NULL
  AND ABS(max_drawdown) > 0.001
  AND ABS(recovery_factor - net_pnl_total / ABS(max_drawdown)) > 0.001
