{#
dbt_project/models/marts/fct_trader_summary.sql

One row per trader with period-level realized performance.

max_drawdown is the worst realized drawdown of the trader; recovery_factor is the
period net result divided by its absolute value. A trader without any drawdown
gets NULL, not infinity.
#}

WITH daily AS (
    SELECT * FROM {{ ref('fct_trader_daily') }}
)

SELECT
    trader_id,
    COUNT(*) AS active_days,
    MIN(trade_date) AS first_trade_date,
    MAX(trade_date) AS last_trade_date,
    SUM(closed_trades) AS trades_total,
    SUM(wins) AS wins,
    SUM(losses) AS losses,
    SUM(flat_trades) AS flat_trades,
    SUM(gross_profit) AS gross_profit,
    SUM(gross_loss) AS gross_loss,
    SUM(net_pnl_day) AS net_pnl_total,
    SUM(wins)::DOUBLE / NULLIF(SUM(closed_trades), 0) AS win_rate,
    SUM(gross_profit) / NULLIF(SUM(gross_loss), 0) AS profit_factor,
    MIN(drawdown) AS max_drawdown,
    SUM(net_pnl_day) / NULLIF(ABS(MIN(drawdown)), 0) AS recovery_factor
FROM daily
GROUP BY trader_id
ORDER BY trader_id
