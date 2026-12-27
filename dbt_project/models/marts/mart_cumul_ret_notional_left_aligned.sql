{#
dbt_project/models/marts/mart_cumul_ret_notional_left_aligned.sql

Cumulative ret_notional by position ordinal, one column per trader. Grain: seq,
running from 1 to the largest position count across all traders.

ret_notional is net PnL per unit of notional, so the curve is leverage-free and
comparable between traders of different size. It is additive by construction:
both PnL and notional scale with position size.

Columns are left-aligned: every trader starts on row 1, and a trader with fewer
positions holds the total flat in the trailing rows.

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
        position_seq AS seq,
        ret_notional
    FROM {{ sequence_rel }}
)

SELECT
    s.seq
    {{- trader_cumul_pivot(traders, col_names, 'p.ret_notional', 's.seq') }}

FROM spine s

LEFT JOIN aligned p
    ON p.seq = s.seq

GROUP BY s.seq
ORDER BY s.seq
