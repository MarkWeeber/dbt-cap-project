{#
dbt_project/tests/assert_trader_position_sequence_complete.sql

Ordinals must run from 1 to n without gaps or repeats.
#}

{%- set sequence_rel = ref('int_trader_position_sequence') -%}

SELECT
    trader_id,
    COUNT(*) AS n,
    MAX(position_seq) AS max_seq,
    COUNT(DISTINCT position_seq) AS distinct_seq
FROM {{ sequence_rel }}
GROUP BY trader_id
HAVING COUNT(*) <> MAX(position_seq)
    OR COUNT(*) <> COUNT(DISTINCT position_seq)
