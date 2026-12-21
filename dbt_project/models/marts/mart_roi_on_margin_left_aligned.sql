{#
dbt_project/models/marts/mart_roi_on_margin_left_aligned.sql

Wide matrix of roi_on_margin by position ordinal, one column per trader. Grain:
seq, running from 1 to the largest position count across all traders.

Columns are left-aligned: row 1 compares every trader's first position, and a
trader with fewer positions leaves NULL in the trailing rows.

Column names are bare trader names, so a renamed trader changes the schema and
needs a --full-refresh.
#}

{%- set get_traders_query -%}
    SELECT trader_id, name
    FROM {{ ref('stg_traders') }}
    WHERE trader_id IS NOT NULL
    ORDER BY trader_id
{%- endset -%}

{%- set results = run_query(get_traders_query) -%}

{%- if execute -%}
    {%- set traders = results.rows -%}
{%- else -%}
    {%- set traders = [] -%}
{%- endif -%}

{%- set col_names = trader_column_names(traders, '') -%}

{%- set sequence_rel = ref('int_trader_position_sequence') -%}

WITH bounds AS (
    SELECT COALESCE(MAX(position_seq), 0) AS max_seq FROM {{ sequence_rel }}
),

spine AS (
    SELECT UNNEST(GENERATE_SERIES(1, max_seq)) AS seq
    FROM bounds
),

aligned AS (
    SELECT
        trader_id,
        position_seq AS seq,
        roi_on_margin
    FROM {{ sequence_rel }}
)

SELECT
    s.seq
    {%- for trader in traders %},

    MAX(
        CASE WHEN p.trader_id = {{ trader['trader_id'] }} THEN p.roi_on_margin END
    ) AS "{{ col_names[loop.index0] }}"
    {%- endfor %}

FROM spine s

LEFT JOIN aligned p
    ON p.seq = s.seq

GROUP BY s.seq
ORDER BY s.seq
