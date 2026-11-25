{#
dbt_project/models/marts/fct_trader_daily.sql

Daily realized performance per trader. Grain: trader_id x trade_date, only days
with at least one realised position.

Drawdown here is realized, not account drawdown: an open losing position that is
never closed contributes nothing until it closes.

All window functions partition by trader and run over the trader's full history,
so a day's cumul_net_pnl depends on every earlier day. Days without trades are
absent; the cumulative is a step function and needs no spine.

expectancy_usdt is NULL below 5 closed trades in a day, because a mean drawn from
one or two outcomes is noise. expectancy_roi is always computed.
#}

WITH base AS (
    SELECT * FROM {{ ref('int_trader_day_realized') }}
),

ratios AS (
    SELECT
        base.*,
        wins::DOUBLE / NULLIF(closed_trades, 0) AS win_rate
    FROM base
),

windowed AS (
    SELECT
        trader_id,
        trade_date,
        closed_trades,
        wins,
        losses,
        flat_trades,
        gross_profit,
        gross_loss,
        net_pnl_day,
        avg_win,
        avg_loss,
        avg_win_roi,
        avg_loss_roi,
        win_rate,
        gross_profit / NULLIF(gross_loss, 0) AS profit_factor,
        CASE
            WHEN closed_trades >= 5
            THEN win_rate * COALESCE(avg_win, 0)
                 - (1 - win_rate) * COALESCE(avg_loss, 0)
        END AS expectancy_usdt,
        win_rate * COALESCE(avg_win_roi, 0)
        - (1 - win_rate) * COALESCE(avg_loss_roi, 0) AS expectancy_roi,
        SUM(net_pnl_day) OVER w AS cumul_net_pnl
    FROM ratios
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
    trader_id,
    trade_date,
    closed_trades,
    wins,
    losses,
    flat_trades,
    gross_profit,
    gross_loss,
    net_pnl_day,
    avg_win,
    avg_loss,
    avg_win_roi,
    avg_loss_roi,
    win_rate,
    profit_factor,
    expectancy_usdt,
    expectancy_roi,
    cumul_net_pnl,
    peak,
    cumul_net_pnl - peak AS drawdown
FROM peaked
ORDER BY trader_id, trade_date
