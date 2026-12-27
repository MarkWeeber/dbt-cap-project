{#
dbt_project/tests/ssert_unrealized_pnl_histogram_row_count.sql

The histogram must emit exactly n_bars rows, empty brackets included.
#}

SELECT *
FROM (SELECT COUNT(*) AS n FROM {{ ref('mart_unrealized_pnl_histogram') }})
WHERE n <> {{ var('n_bars', 50) | int }}
