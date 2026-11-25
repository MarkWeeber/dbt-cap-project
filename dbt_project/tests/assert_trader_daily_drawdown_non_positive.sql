{#
dbt_project/tests/assert_trader_daily_drawdown_non_positive.sql
#}
SELECT * FROM {{ ref('fct_trader_daily') }} WHERE drawdown > 0.001
