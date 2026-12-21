{#
dbt_project/tests/assert_trader_day_realized_profit_factor_recomputes.sql

profit_factor must come out of the two sums, and must be NULL exactly when there
was nothing to divide by.
#}

SELECT *
FROM {{ ref('int_trader_day_realized') }}
WHERE (gross_loss > 0 AND ABS(profit_factor - gross_profit / gross_loss) > 0.001)
   OR (gross_loss = 0 AND profit_factor IS NOT NULL) OR (gross_loss > 0 AND profit_factor IS NULL)