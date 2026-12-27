{#
dbt_project/models/marts/mart_roi_on_margin_right_aligned.sql

The same matrix as mart_roi_on_margin_left_aligned, right-aligned instead of
left: the largest position count sets the last row, and every trader's most
recent position sits on it. A trader with fewer positions leaves NULL in the
leading rows.

Read the last row as the state at the end of the window.

Traders are generated as columns from int_trader_position_sequence rather than
stg_traders, so only traders that actually hold a position get a column and no
column is empty for its whole length.

Column names are bare trader names, so a renamed trader changes the schema and
needs a --full-refresh.
#}

{%- set get_traders_query -%}
    SELECT DISTINCT trader_id, COALESCE(trader_name, '') AS name
    FROM {{ ref('int_trader_position_sequence') }}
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
        (SELECT max_seq FROM bounds) - position_seq_desc + 1 AS seq,
        roi_on_margin
    FROM {{ sequence_rel }}
)

SELECT
    s.seq
    {{- trader_pivot(traders, col_names, 'MAX', 'p.roi_on_margin') }}

FROM spine s

LEFT JOIN aligned p
    ON p.seq = s.seq

GROUP BY s.seq
ORDER BY s.seq
