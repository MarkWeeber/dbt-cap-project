{#
dbt_project/tests/assert_trader_day_realized_covers_positions.sql

No realised position may be dropped or double counted: the sum of closed_trades
must equal the number of positions carrying a realisation moment.
#}

{%- set positions_rel = ref('int_positions') -%}
{%- set realized_rel = ref('int_trader_day_realized') -%}

WITH expected AS (
    SELECT count(*) AS n
    FROM {{ positions_rel }}
    WHERE COALESCE(
              closed_at,
              CASE WHEN status = 'PARTIALLY_CLOSED' THEN updated_at END
          ) IS NOT NULL
),
actual AS (
    SELECT coalesce(sum(closed_trades), 0) AS n FROM {{ realized_rel }}
)

SELECT a.n AS actual_n, e.n AS expected_n
FROM actual a
CROSS JOIN expected e
WHERE a.n <> e.n
