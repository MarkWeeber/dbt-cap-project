{#
dbt_project/models/intermediate/int_trader_day_realized.sql

Realized trading outcome per trader per day of realisation.
Grain: trader_id x trade_date. Only days with at least one realised position appear.

Realisation is dated by closed_at. A partially closed position has no closed_at,
so it is dated by updated_at — the same inference the MTM layer uses: the broker
sets closed_at only on full closure, and gross_pnl reproduces exactly from
close_price and closed_volume, which proves a single close event.

Positions still open at the end of the window have no realisation moment and are
absent by construction.

Zero-PnL trades are counted in flat_trades so that
wins + losses + flat_trades = closed_trades holds exactly.

ROI is computed against margin, entry_price * closed_volume / leverage, because
the broker roi does not reconcile for partially closed positions.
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
        net_pnl,
        net_pnl / NULLIF(entry_price * closed_volume / leverage, 0) AS roi_calc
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
    SUM(CASE WHEN net_pnl > 0 THEN net_pnl ELSE 0 END) AS gross_profit,
    ABS(SUM(CASE WHEN net_pnl < 0 THEN net_pnl ELSE 0 END)) AS gross_loss,
    SUM(net_pnl) AS net_pnl_day,
    AVG(net_pnl) FILTER (WHERE net_pnl > 0) AS avg_win,
    AVG(ABS(net_pnl)) FILTER (WHERE net_pnl < 0) AS avg_loss,
    AVG(roi_calc) FILTER (WHERE net_pnl > 0) AS avg_win_roi,
    AVG(ABS(roi_calc)) FILTER (WHERE net_pnl < 0) AS avg_loss_roi
FROM realised
GROUP BY trader_id, trade_date
ORDER BY trader_id, trade_date
