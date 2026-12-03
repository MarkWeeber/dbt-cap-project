{#
dbt_project/models/marts/fct_trader_summary.sql

One row per trader with period-level realized performance.

max_drawdown is the worst realized drawdown of the trader and recovery_factor is
the period net result divided by its absolute value; a trader without drawdown
gets NULL, not infinity.

max_drawdown_pct expresses the same drawdown against gross profit, so it is
comparable between traders of different size. ret_notional_total is the
leverage-free return of the whole period.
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
    SUM(long_trades) AS long_trades,
    SUM(short_trades) AS short_trades,
    SUM(liquidations) AS liquidations_total,
    SUM(scaled_in_trades) AS scaled_in_trades,
    SUM(gross_profit) AS gross_profit,
    SUM(gross_loss) AS gross_loss,
    SUM(net_pnl_day) AS net_pnl_total,
    SUM(notional_total) AS notional_total,
    SUM(funding_total) AS funding_total,
    SUM(fees_total) AS fees_total,
    SUM(margin_total) AS margin_total,
    SUM(notional_total) / NULLIF(SUM(margin_total), 0) AS avg_leverage,
    MAX(max_leverage) AS max_leverage,
    AVG(avg_duration_hours) AS avg_duration_hours,
    SUM(wins)::DOUBLE / NULLIF(SUM(closed_trades), 0) AS win_rate,
    SUM(long_trades)::DOUBLE / NULLIF(SUM(closed_trades), 0) AS long_share,
    SUM(gross_profit) / NULLIF(SUM(gross_loss), 0) AS profit_factor,
    SUM(net_pnl_day) / NULLIF(SUM(notional_total), 0) AS ret_notional_total,
    MIN(drawdown) AS max_drawdown,
    MIN(drawdown) / NULLIF(SUM(gross_profit), 0) AS max_drawdown_pct,
    SUM(net_pnl_day) / NULLIF(ABS(MIN(drawdown)), 0) AS recovery_factor,
    SUM(long_net_pnl) AS long_net_pnl,
    SUM(short_net_pnl) AS short_net_pnl,
    SUM(cross_trades) AS cross_trades,
    SUM(isolated_trades) AS isolated_trades
FROM daily
GROUP BY trader_id
ORDER BY trader_id
