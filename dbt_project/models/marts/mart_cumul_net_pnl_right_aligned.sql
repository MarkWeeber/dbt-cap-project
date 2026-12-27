{#
dbt_project/models/marts/mart_cumul_net_pnl_right_aligned.sql

The same curve as mart_cumul_net_pnl_left_aligned, right-aligned: the largest
position count sets the last row and every trader's most recent position sits on
it, so all traders finish at the right edge. Leading rows are empty for traders
with fewer positions.

The right edge therefore reads as the period result and the rows to its left as
the path that led there — a recent-form view rather than a growth view.

Traders are generated as columns from int_trader_position_sequence, so only
traders that hold a position get a column.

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
        net_pnl
    FROM {{ sequence_rel }}
)

SELECT
    s.seq
    {{- trader_cumul_pivot(traders, col_names, 'p.net_pnl', 's.seq') }}

FROM spine s

LEFT JOIN aligned p
    ON p.seq = s.seq

GROUP BY s.seq
ORDER BY s.seq
