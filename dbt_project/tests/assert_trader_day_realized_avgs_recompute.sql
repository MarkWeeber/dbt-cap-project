{#
dbt_project/tests/assert_trader_day_realized_avgs_recompute.sql

avg_win and avg_loss must fall out of the sums they are supposed to be derived
from. Compared with a tolerance for the same reason as the totals.
#}

SELECT *
FROM {{ ref('int_trader_day_realized') }}
WHERE (wins > 0 AND ABS(avg_win - gross_profit / wins) > 0.001)
   OR (losses > 0 AND ABS(avg_loss - gross_loss / losses) > 0.001)
   OR (wins = 0 AND avg_win <> 0)
   OR (losses = 0 AND avg_loss <> 0)
