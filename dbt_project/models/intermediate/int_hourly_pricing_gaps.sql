{{ config(materialized='table', tags=['hourly']) }}

{#
dbt_project/models/intermediate/int_hourly_pricing_gaps.sql

Hours where an open position had no close price for its symbol. The PnL
matrix values such hours at zero, so this model is the only place where the
gap stays visible.
Prices are read in long form, independently of the matrix's symbol-to-column
CASE, so a wrong mapping there would also surface here.
#}


WITH long_prices AS (
    SELECT
        "timestamp" AS hour,
        UPPER(REPLACE(trader_col, '_close', '')) AS symbol,
        v AS mark_price
    FROM (
        UNPIVOT {{ ref('int_close_h1') }}
        ON COLUMNS(* EXCLUDE ("timestamp"))
        INTO NAME trader_col VALUE v
    )
)

SELECT
    l.hour,
    COUNT(*) AS unpriced_positions
FROM long_prices l
INNER JOIN {{ ref('int_positions') }} p
    ON UPPER(p.symbol) = l.symbol
   AND {{ positions_is_within_hour('l.hour', 'p.opened_at', 'p.closed_at') }}
WHERE l.mark_price IS NULL
GROUP BY l.hour
ORDER BY l.hour