{#
dbt_project/tests/assert_trader_day_realized_matches_positions.sql

The daily net result must add up to the position-level net result per trader.
Sums are compared with a tolerance: the same values added in a different order
differ in the last double digits.
#}

{%- set positions_rel = ref('int_positions') -%}
{%- set realized_rel = ref('int_trader_day_realized') -%}

WITH expected AS (
    SELECT trader_id, sum(net_pnl) AS net_pnl_total
    FROM {{ positions_rel }}
    WHERE COALESCE(
              closed_at,
              CASE WHEN status = 'PARTIALLY_CLOSED' THEN updated_at END
          ) IS NOT NULL
    GROUP BY trader_id
),
actual AS (
    SELECT trader_id, sum(net_pnl_day) AS net_pnl_total
    FROM {{ realized_rel }}
    GROUP BY trader_id
)

SELECT
    coalesce(a.trader_id, e.trader_id) AS trader_id,
    a.net_pnl_total AS actual_total,
    e.net_pnl_total AS expected_total
FROM actual a
FULL OUTER JOIN expected e ON e.trader_id = a.trader_id
WHERE a.trader_id IS NULL
   OR e.trader_id IS NULL
   OR abs(a.net_pnl_total - e.net_pnl_total) > 0.001
