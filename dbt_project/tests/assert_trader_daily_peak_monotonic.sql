{#
dbt_project/tests/assert_trader_daily_peak_monotonic.sql

peak is a running maximum and may never fall.
#}

WITH compared AS (
    SELECT
        trader_id,
        trade_date,
        peak,
        LAG(peak) OVER (PARTITION BY trader_id ORDER BY trade_date) AS prev_peak
    FROM {{ ref('fct_trader_daily') }}
)

SELECT *
FROM compared
WHERE prev_peak IS NOT NULL
  AND peak < prev_peak - 0.001
