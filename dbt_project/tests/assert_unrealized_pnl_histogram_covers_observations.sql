{#
dbt_project/tests/assert_unrealized_pnl_histogram_covers_observations.sql

Every counted observation must land in exactly one bracket: the sum of all
brackets must equal the number of trader-hours that actually held a position.
#}

WITH expected AS (
    SELECT COUNT(*) AS n
    FROM (
        UNPIVOT {{ ref('int_unrealized_pnl_hourly') }}
        ON COLUMNS(* EXCLUDE (time))
        INTO NAME trader_col VALUE v
    ) p
    INNER JOIN (
        UNPIVOT {{ ref('int_open_position_counts_all_hourly') }}
        ON COLUMNS(* EXCLUDE (time))
        INTO NAME trader_col VALUE v
    ) c
        ON c.time = p.time
       AND c.trader_col = p.trader_col || '_count'
    WHERE c.v > 0
),

actual AS (
    SELECT SUM(n) AS n
    FROM (
        UNPIVOT {{ ref('mart_unrealized_pnl_histogram') }}
        ON COLUMNS(* EXCLUDE (bucket_index, bracket, lower_bound, upper_bound))
        INTO NAME trader_col VALUE n
    )
)

SELECT e.n AS expected, a.n AS actual
FROM expected e, actual a
WHERE e.n <> a.n
