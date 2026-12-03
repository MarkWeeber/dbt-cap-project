{#
dbt_project/tests/assert_positions_risk_block_recomputes.sql

The derived risk columns must fall out of their own inputs.
#}

SELECT *
FROM {{ ref('int_positions') }}
WHERE (leverage > 0 AND closed_volume > 0
       AND ABS(margin - entry_price * closed_volume / leverage) > 0.000001)
   OR (closed_volume > 0 AND entry_price > 0
       AND ABS(notional - entry_price * opened_volume) > 0.000001)
   OR (closed_at IS NOT NULL AND duration_seconds < 0)
