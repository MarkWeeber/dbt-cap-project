{#
dbt_project/tests/assert_trader_summary_max_drawdown_matches_daily.sql

The summary maximum drawdown must equal the worst daily drawdown of that trader.
#}

WITH worst AS (
    SELECT trader_id, MIN(drawdown) AS max_drawdown
    FROM {{ ref('fct_trader_daily') }}
    GROUP BY trader_id
)

SELECT
    s.trader_id,
    s.max_drawdown AS summary_value,
    w.max_drawdown AS daily_value
FROM {{ ref('fct_trader_summary') }} s
FULL OUTER JOIN worst w ON w.trader_id = s.trader_id
WHERE s.trader_id IS NULL
   OR w.trader_id IS NULL
   OR ABS(s.max_drawdown - w.max_drawdown) > 0.001
