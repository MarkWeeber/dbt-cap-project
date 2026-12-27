{#
dbt_project/models/intermediate/int_trader_position_sequence.sql

Every position with its ordinal inside the trader, forward and backward. Grain:
one row per position.

position_seq counts from the trader's first position upward, position_seq_desc
counts from the last one downward, so the two always sum to position count + 1.

Ordering is by opened_at with position_id as tiebreaker: opened_at collides
between positions and without the tiebreaker the numbering would not be stable
between runs.

ROI is roi_on_margin, recomputed against margin. The broker roi field is not
carried: it does not reconcile for partially closed positions, where the
platform divides by a denominator it does not expose.

ret_notional is net PnL per unit of notional. It is leverage-free, so a
cumulative curve built on it stays comparable between traders, and it cannot
reach -1 the way roi_on_margin can.
#}

WITH positions AS (
    SELECT
        trader_id,
        position_id,
        opened_at,
        roi_on_margin,
        net_pnl,
        ret_notional
    FROM {{ ref('int_positions') }}
),

sequenced AS (
    SELECT
        trader_id,
        position_id,
        opened_at,
        roi_on_margin,
        net_pnl,
        ret_notional,
        ROW_NUMBER() OVER (
            PARTITION BY trader_id
            ORDER BY opened_at ASC, position_id ASC
        ) AS position_seq,
        ROW_NUMBER() OVER (
            PARTITION BY trader_id
            ORDER BY opened_at DESC, position_id DESC
        ) AS position_seq_desc
    FROM positions
)

SELECT
    t.name AS trader_name,
    s.trader_id,
    s.position_id,
    s.opened_at,
    s.roi_on_margin,
    s.net_pnl,
    s.ret_notional,
    s.position_seq,
    s.position_seq_desc
FROM sequenced s
LEFT JOIN {{ ref('stg_traders') }} t
    ON t.trader_id = s.trader_id
ORDER BY s.trader_id, s.position_seq
