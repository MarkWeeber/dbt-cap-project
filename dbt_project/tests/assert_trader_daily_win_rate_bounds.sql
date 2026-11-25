{#
dbt_project/tests/assert_trader_daily_win_rate_bounds.sql
#}

SELECT * FROM {{ ref('fct_trader_daily') }} WHERE win_rate < 0 OR win_rate > 1
