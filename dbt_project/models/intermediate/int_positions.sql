{#
dbt_project/models/intermediate/int_positions.sql

Positions of approved symbols with typed timestamps, a surrogate key and the
risk block derived from them.

The risk block exists so analysis never has to re-derive it:

  notional            entry price times opened volume, the exposure taken
  closed_notional     entry price times closed volume, the exposure realised
  remaining_notional  entry price times remaining volume, the exposure still open
  margin              closed_notional divided by leverage
  roi_on_margin       net PnL per unit of margin, leverage-scaled
  ret_notional        net PnL per unit of notional, leverage-free and therefore
                      comparable between traders
  duration_seconds    holding time, NULL while the position is open
  duration_hours      the same in hours, for readable aggregates
  is_liquidated       liquidation_fee above zero
  is_scaled_in        peak size above the opened size
  fee_ratio           trading fee per unit of realised notional
  funding_ratio       funding per unit of realised notional

Casts happen in the CTE, not in the body, so the surrogate key and the output
column hash the same value and the key stays reproducible from this table.
#}

WITH _pos AS (
    SELECT
        * EXCLUDE (opened_at, closed_at, updated_at),
        to_timestamp(opened_at / 1000.0) AS opened_at,
        to_timestamp(closed_at / 1000.0) AS closed_at,
        to_timestamp(updated_at / 1000.0) AS updated_at
    FROM {{ ref('stg_positions') }}
)

SELECT
    {{ dbt_utils.generate_surrogate_key(['position_id', 'trader_id', 'opened_at', 'side']) }} AS position_sk,
    position_id,
    trader_id,
    market_type,
    symbol,
    side,
    status,
    is_fully_closed,
    margin_mode,
    leverage,
    entry_price,
    close_price,
    opened_volume,
    closed_volume,
    remaining_volume,
    max_open_interest,
    gross_pnl,
    funding_pnl,
    trading_fee,
    liquidation_fee,
    net_pnl,
    roi,
    pnl_currency,
    entry_price * opened_volume AS notional,
    entry_price * closed_volume AS closed_notional,
    entry_price * remaining_volume AS remaining_notional,
    entry_price * closed_volume / NULLIF(leverage, 0) AS margin,
    net_pnl / NULLIF(entry_price * closed_volume / NULLIF(leverage, 0), 0) AS roi_on_margin,
    net_pnl / NULLIF(entry_price * closed_volume, 0) AS ret_notional,
    epoch(closed_at - opened_at) AS duration_seconds,
    epoch(closed_at - opened_at) / 3600.0 AS duration_hours,
    liquidation_fee > 0 AS is_liquidated,
    max_open_interest > opened_volume AS is_scaled_in,
    trading_fee / NULLIF(entry_price * closed_volume, 0) AS fee_ratio,
    funding_pnl / NULLIF(entry_price * closed_volume, 0) AS funding_ratio,
    opened_at,
    closed_at,
    updated_at
FROM _pos
WHERE symbol IN (SELECT symbol FROM {{ ref('stg_symbols') }})
ORDER BY opened_at ASC
