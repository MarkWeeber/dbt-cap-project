{#
dbt_project/tests/assert_trader_day_realized_notional_matches_positions.sql

Realised notional per trader must add up to the position-level value.
#}

{%- set positions_rel = ref('int_positions') -%}
{%- set realized_rel = ref('int_trader_day_realized') -%}

WITH expected AS (
    SELECT trader_id, SUM(closed_notional) AS n
    FROM {{ positions_rel }}
    WHERE COALESCE(
              closed_at,
              CASE WHEN status = 'PARTIALLY_CLOSED' THEN updated_at END
          ) IS NOT NULL
    GROUP BY trader_id
),
actual AS (
    SELECT trader_id, SUM(notional_total) AS n FROM {{ realized_rel }} GROUP BY trader_id
)

SELECT
    COALESCE(a.trader_id, e.trader_id) AS trader_id,
    a.n AS actual_n,
    e.n AS expected_n
FROM actual a
FULL OUTER JOIN expected e ON e.trader_id = a.trader_id
WHERE a.trader_id IS NULL
   OR e.trader_id IS NULL
   OR ABS(a.n - e.n) > 0.001
