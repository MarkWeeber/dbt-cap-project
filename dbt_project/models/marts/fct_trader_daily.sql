{#
dbt_project/models/marts/fct_trader_daily.sql

Daily realized performance per trader. Grain: trader_id x trade_date, only days
with at least one realised position.

This model adds only what needs the trader's history: the cumulative and
drawdown chain. win_rate, profit_factor and all three expectancy variants are
computed upstream in int_trader_day_realized and passed through unchanged.

Drawdown here is realized, not account drawdown: an open losing position
contributes nothing until it closes.

Window functions partition by trader and run over the trader's full history, so
a row depends on every earlier row. Days without trades are absent; the
cumulative is a step function and needs no spine.
#}

WITH base AS (
    SELECT * FROM {{ ref('int_trader_day_realized') }}
),

windowed AS (
    SELECT
        trader_id,
        trade_date,
        closed_trades,
        wins,
        losses,
        flat_trades,
        long_trades,
        short_trades,
        cross_trades,
        isolated_trades,
        liquidations,
        scaled_in_trades,
        gross_profit,
        gross_loss,
        net_pnl_day,
        long_net_pnl,
        short_net_pnl,
        notional_total,
        margin_total,
        funding_total,
        fees_total,
        avg_win,
        avg_loss,
        avg_win_roi,
        avg_loss_roi,
        avg_win_ret_notional,
        avg_loss_ret_notional,
        avg_leverage,
        max_leverage,
        avg_duration_hours,
        median_duration_hours,
        win_rate,
        profit_factor,
        expectancy_usdt,
        expectancy_roi,
        expectancy_ret_notional,
        SUM(net_pnl_day) OVER w AS cumul_net_pnl
    FROM base
    WINDOW w AS (
        PARTITION BY trader_id
        ORDER BY trade_date
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    )
),

peaked AS (
    SELECT
        windowed.*,
        GREATEST(0, MAX(cumul_net_pnl) OVER w) AS peak
    FROM windowed
    WINDOW w AS (
        PARTITION BY trader_id
        ORDER BY trade_date
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    )
)

SELECT
    *,
    cumul_net_pnl - peak AS drawdown
FROM peaked
ORDER BY trader_id, trade_date
