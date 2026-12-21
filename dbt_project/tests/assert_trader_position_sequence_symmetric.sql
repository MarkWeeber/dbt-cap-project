{#
dbt_project/tests/assert_trader_position_sequence_symmetric.sql

Forward and backward ordinals must mirror each other: for a trader with n
positions the pair always sums to n + 1.
#}

{%- set sequence_rel = ref('int_trader_position_sequence') -%}

WITH per_trader AS (
    SELECT trader_id, COUNT(*) AS n
    FROM {{ sequence_rel }}
    GROUP BY trader_id
)

SELECT s.trader_id, s.position_seq, s.position_seq_desc, p.n
FROM {{ sequence_rel }} s
JOIN per_trader p ON p.trader_id = s.trader_id
WHERE s.position_seq + s.position_seq_desc <> p.n + 1
