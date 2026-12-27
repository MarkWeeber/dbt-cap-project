{#
dbt_project/models/marts/mart_unrealized_pnl_histogram.sql

Histogram of unrealized PnL: one row per equal-width bracket over the full value
range, one column per trader, and the count of that trader's hourly marks that
fall into the bracket.

Brackets span the global minimum to the global maximum across all traders, split
into var('n_bars'). Every bracket is emitted even when empty, so the axis is
continuous and bar order is stable.

Only hours where the trader actually held something are counted: the PnL matrix
fills a trader's idle hours with 0, and without the join against the counts
matrix every zero would land in the bracket that crosses zero and swamp it. A
genuine 0 from two positions cancelling out is still counted, which is rare
enough to ignore.

A zero-width range (every value identical) puts everything in the first bracket.

Outliers stretch the range, so a single large trader flattens the shape. Lower
n_bars if the bars come out mostly empty.

The trader list comes from stg_traders, the same source the PnL matrix builds its
columns from, so the mart carries a column for every trader the matrix carries.

Column names are bare trader names, so a renamed trader changes the schema and
needs a --full-refresh.
#}

{%- set n_bars = var('n_bars', 50) | int -%}

{%- if n_bars < 1 -%}
    {{ exceptions.raise_compiler_error('n_bars must be >= 1, got ' ~ n_bars) }}
{%- endif -%}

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

WITH pnl_long AS (
    SELECT time, trader_col, v
    FROM (
        UNPIVOT {{ ref('int_unrealized_pnl_hourly') }}
        ON COLUMNS(* EXCLUDE (time))
        INTO NAME trader_col VALUE v
    )
),

count_long AS (
    SELECT time, trader_col, v
    FROM (
        UNPIVOT {{ ref('int_open_position_counts_all_hourly') }}
        ON COLUMNS(* EXCLUDE (time))
        INTO NAME trader_col VALUE v
    )
),

observed AS (
    SELECT
        p.time,
        p.trader_col,
        p.v
    FROM pnl_long p
    INNER JOIN count_long c
        ON c.time = p.time
       AND c.trader_col = p.trader_col || '_count'
    WHERE c.v > 0
),

bounds AS (
    SELECT
        MIN(v) AS lo,
        MAX(v) AS hi,
        (MAX(v) - MIN(v)) / {{ n_bars }} AS width
    FROM observed
),

buckets AS (
    SELECT
        i AS bucket_index,
        lo + (i - 1) * width AS lower_bound,
        lo + i * width AS upper_bound
    FROM bounds
    CROSS JOIN UNNEST(GENERATE_SERIES(1, {{ n_bars }})) AS t(i)
),

bucketed AS (
    SELECT
        CASE
            WHEN b.width = 0 THEN 1
            ELSE LEAST(GREATEST(FLOOR((o.v - b.lo) / b.width) + 1, 1), {{ n_bars }})
        END AS bucket_index,
        o.trader_col
    FROM observed o
    CROSS JOIN bounds b
),

trader_map AS (
    SELECT col_name, trader_id
    FROM (
        VALUES
        {%- for trader in traders %}
        ('{{ col_names[loop.index0] }}', '{{ trader['trader_id'] }}')
        {%- if not loop.last %},{% endif %}
        {%- endfor %}
    ) AS t(col_name, trader_id)
),

counted AS (
    SELECT
        b.bucket_index,
        m.trader_id,
        COUNT(*) AS n
    FROM bucketed b
    INNER JOIN trader_map m
        ON m.col_name = b.trader_col
    GROUP BY 1, 2
)

SELECT
    b.bucket_index,
    b.lower_bound,
    b.upper_bound,
    '(' || ROUND(b.lower_bound, 4) || ':' || ROUND(b.upper_bound, 4) || ')' AS bracket
    {{- trader_pivot(traders, col_names, 'SUM', 'c.n', '0') }}

FROM buckets b
LEFT JOIN counted c
    ON c.bucket_index = b.bucket_index

GROUP BY b.bucket_index, b.lower_bound, b.upper_bound
ORDER BY b.lower_bound