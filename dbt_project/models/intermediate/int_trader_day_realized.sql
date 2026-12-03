{#
dbt_project/models/intermediate/int_trader_day_realized.sql

Realized trading outcome per trader per day of realisation. Grain:
trader_id x trade_date. Only days with at least one realised position appear.

Realisation is dated by closed_at. A partially closed position has no closed_at,
so it is dated by updated_at: the broker sets closed_at only on full closure, and
gross_pnl reproduces exactly from close_price and closed_volume, which proves a
single close event.

Positions still open at the end of the window have no realisation moment and are
absent by construction.

Zero-PnL trades are counted in flat_trades so that
wins + losses + flat_trades = closed_trades holds exactly.

Both margin-based and notional-based ROI columns are carried: the first matches
the broker convention, the second is leverage-free and comparable across traders.
#}

WITH realised AS (
    SELECT
        trader_id,
        CAST(
            COALESCE(
                closed_at,
                CASE WHEN status = 'PARTIALLY_CLOSED' THEN updated_at END
            ) AS DATE
        ) AS trade_date,
        side,
        margin_mode,
        leverage,
        net_pnl,
        funding_pnl,
        trading_fee,
        closed_notional,
        margin,
        roi_on_margin,
        ret_notional,
        duration_hours,
        is_liquidated,
        is_scaled_in
    FROM {{ ref('int_positions') }}
    WHERE COALESCE(
              closed_at,
              CASE WHEN status = 'PARTIALLY_CLOSED' THEN updated_at END
          ) IS NOT NULL
)

SELECT
    trader_id,
    trade_date,
    COUNT(*) AS closed_trades,
    COUNT(*) FILTER (WHERE net_pnl > 0) AS wins,
    COUNT(*) FILTER (WHERE net_pnl < 0) AS losses,
    COUNT(*) FILTER (WHERE net_pnl = 0) AS flat_trades,
    COUNT(*) FILTER (WHERE side = 'LONG') AS long_trades,
    COUNT(*) FILTER (WHERE side = 'SHORT') AS short_trades,
    COUNT(*) FILTER (WHERE margin_mode = 'CROSS') AS cross_trades,
    COUNT(*) FILTER (WHERE margin_mode = 'ISOLATED') AS isolated_trades,
    COUNT(*) FILTER (WHERE is_liquidated) AS liquidations,
    COUNT(*) FILTER (WHERE is_scaled_in) AS scaled_in_trades,
    SUM(CASE WHEN net_pnl > 0 THEN net_pnl ELSE 0 END) AS gross_profit,
    ABS(SUM(CASE WHEN net_pnl < 0 THEN net_pnl ELSE 0 END)) AS gross_loss,
    SUM(net_pnl) AS net_pnl_day,
    SUM(CASE WHEN side = 'LONG' THEN net_pnl ELSE 0 END) AS long_net_pnl,
    SUM(CASE WHEN side = 'SHORT' THEN net_pnl ELSE 0 END) AS short_net_pnl,
    SUM(closed_notional) AS notional_total,
    SUM(margin) AS margin_total,
    SUM(funding_pnl) AS funding_total,
    SUM(trading_fee) AS fees_total,
    AVG(net_pnl) FILTER (WHERE net_pnl > 0) AS avg_win,
    AVG(ABS(net_pnl)) FILTER (WHERE net_pnl < 0) AS avg_loss,
    AVG(roi_on_margin) FILTER (WHERE net_pnl > 0) AS avg_win_roi,
    AVG(ABS(roi_on_margin)) FILTER (WHERE net_pnl < 0) AS avg_loss_roi,
    AVG(ret_notional) FILTER (WHERE net_pnl > 0) AS avg_win_ret_notional,
    AVG(ABS(ret_notional)) FILTER (WHERE net_pnl < 0) AS avg_loss_ret_notional,
    AVG(leverage) AS avg_leverage,
    MAX(leverage) AS max_leverage,
    AVG(duration_hours) AS avg_duration_hours,
    MEDIAN(duration_hours) AS median_duration_hours
FROM realised
GROUP BY trader_id, trade_date
ORDER BY trader_id, trade_date
