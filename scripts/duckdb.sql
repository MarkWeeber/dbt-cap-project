SET TimeZone='UTC';

--- LIST SCHEMAS
SHOW SCHEMAS;

--- LIST TABLES
SHOW ALL TABLES;

--- SOME TABLES
SELECT * FROM RAW.RAW_BTCUSDT_D1 LIMIT 10;

SELECT * FROM DEV.BTCUSDT_D1 LIMIT 10;

--- DROPPING WHOLE DEV
DROP SCHEMA DEV CASCADE;

--- SOME TESTS
SELECT * FROM RAW.RAW_BTCUSDT_D1 WHERE Open IS NULL;

SELECT * FROM RAW.RAW_XRPUSDT_H1 WHERE high IS NULL;

SELECT * FROM "dev"."RAW"."RAW_XRPUSDT_H1" LIMIT 1000

--- TESTING THE JOIN OF positions and open_positions
SELECT * FROM "dev"."DEV"."open_positions" AS op INNER JOIN "dev"."DEV"."positions" as p ON op.trader_id = p.trader_id ORDER BY op.trader_id LIMIT 10;

--- counting trader's overall open positions
SELECT trader_id, COUNT(*) AS count FROM "dev"."DEV"."open_positions" GROUP BY trader_id ORDER BY count; 

--- fidning trader's overall history positions
SELECT trader_id, COUNT(*) AS count FROM "dev"."DEV"."positions" GROUP BY trader_id ORDER BY count; 

--- SOME CTEs
WITH trader_with_least_history_trades AS (
    SELECT trader_id, COUNT(*) AS count FROM "dev"."DEV"."positions" GROUP BY trader_id ORDER BY count LIMIT 1
),
trader_with_least_open_trades AS (
    SELECT trader_id, COUNT(*) AS count FROM "dev"."DEV"."open_positions" GROUP BY trader_id ORDER BY count LIMIT 1
),
all_trades AS (
    SELECT * FROM "dev"."DEV"."open_positions" AS op FULL OUTER JOIN "dev"."DEV"."positions" as p ON op.trader_id = p.trader_id ORDER BY op.trader_id
)
SELECT * FROM all_trades WHERE trader_id = (SELECT trader_id FROM trader_with_least_open_trades);

--- 

SELECT * FROM (
  SELECT * FROM './dbt_project/seeds/positions.csv'
) AS _query
WHERE "is_fully_closed" IN ('false')

--- testing combining orders and positions tables
SELECT 
    o.*
FROM "dev"."DEV"."orders" o
JOIN "dev"."DEV"."positions" p
    ON o.trader_id = p.trader_id
   AND o.symbol = p.symbol
   -- fitting into time window
   AND o.created_at_ts >= p.opened_at_ts
   AND o.created_at_ts <= COALESCE(p.closed_at_ts, p.updated_at)
WHERE p.trader_id = 4555301969096159497
  AND p.position_id = 1127582159478145024;


--- testing some orders.csv 
with b as (
    select min(created_at) as mn, max(updated_at) as mx, count(*) as n
    from 'dbt_project/seeds/orders.csv'
)
select *
from b
where n > 0
  and (mx - mn) < 20 * 86400000;

--- SOME TESTS FOR CLEAN UPS:
SELECT * FROM 'dbt_project/seeds/positions.csv'
WHERE closed_at IS NULL;



--- SOME TESTS:
SELECT UPPER(symbol) FROM unnest(['btcusdt','ethusdt']) AS t(symbol);

SELECT current_setting('TimeZone');


SELECT count(*) FROM "dev"."DEV"."int_hourly_pricing_gaps";


SET TimeZone='UTC';
SELECT trader_id, count(*) AS n
FROM "dev"."DEV"."int_positions"
GROUP BY 1 ORDER BY 2 DESC LIMIT 5;

SELECT time, "r2d20_count"
FROM "dev"."DEV"."int_open_position_counts_all_hourly"
WHERE time BETWEEN TIMESTAMPTZ '2026-09-01 00:00:00+00' AND TIMESTAMPTZ '2026-09-30 23:00:00+00'
ORDER BY time;

SELECT count(*) AS expected
FROM "dev"."DEV"."int_positions"
WHERE opened_at < TIMESTAMPTZ '2026-09-01 04:00:00+00'
  AND (closed_at > TIMESTAMPTZ '2026-09-01 03:00:00+00' OR closed_at IS NULL);

  SELECT count(*) FROM "dev"."DEV"."int_positions"
WHERE trader_id = 4555301967502323994
  AND opened_at >= TIMESTAMPTZ '2026-09-01 00:00:00+00';

  SELECT
  p.*, t.name
  FROM "dev"."DEV"."int_positions" AS p
  INNER JOIN "dev"."DEV"."traders" AS t
  ON p.trader_id = t.trader_id
WHERE
  p.opened_at >= TIMESTAMPTZ '2026-09-01 00:00:00+00' OR p.closed_at >= TIMESTAMPTZ '2026-09-01 00:00:00+00'
ORDER BY "opened_at" DESC


SELECT *
  FROM "dev"."DEV"."int_open_position_counts_all_hourly"
  WHERE
  "time" >= TIMESTAMPTZ '2026-09-01 00:00:00+00'
  ORDER BY "time" DESC

--- checking model int_trader_day_realized
SELECT trade_date, closed_trades, wins, losses, net_pnl_day
FROM "dev"."DEV"."int_trader_day_realized"
WHERE trader_id = 4555302040718094637
  AND trade_date BETWEEN DATE '2026-06-24' AND DATE '2026-06-26';


SELECT
    trader_id,
    CAST(COALESCE(closed_at, CASE WHEN status = 'PARTIALLY_CLOSED' THEN updated_at END) AS DATE) AS d,
    count(*) AS n
FROM "dev"."DEV"."int_positions"
WHERE COALESCE(closed_at, CASE WHEN status = 'PARTIALLY_CLOSED' THEN updated_at END) IS NOT NULL
GROUP BY 1, 2
HAVING count(*) >= 4
ORDER BY n DESC
LIMIT 10;

SELECT
    count(*) AS closed_trades,
    count(*) FILTER (WHERE net_pnl > 0) AS wins,
    count(*) FILTER (WHERE net_pnl < 0) AS losses,
    count(*) FILTER (WHERE net_pnl = 0) AS flat_trades,
    sum(CASE WHEN net_pnl > 0 THEN net_pnl ELSE 0 END) AS gross_profit,
    abs(sum(CASE WHEN net_pnl < 0 THEN net_pnl ELSE 0 END)) AS gross_loss,
    sum(net_pnl) AS net_pnl_day
FROM "dev"."DEV"."int_positions"
WHERE trader_id = 4555301967502323994
  AND CAST(COALESCE(closed_at, CASE WHEN status = 'PARTIALLY_CLOSED' THEN updated_at END) AS DATE) = DATE '2026-08-21T00:00:00.000Z';

SELECT
    net_pnl,
    entry_price,
    closed_volume,
    leverage,
    entry_price * closed_volume / leverage AS margin,
    net_pnl / NULLIF(entry_price * closed_volume / leverage, 0) AS roi_calc
FROM "dev"."DEV"."int_positions"
WHERE trader_id = 4555301967502323994
  AND CAST(COALESCE(closed_at, CASE WHEN status = 'PARTIALLY_CLOSED' THEN updated_at END) AS DATE) = DATE '2026-08-21T00:00:00.000Z'
ORDER BY net_pnl;


SELECT count(*) FROM "dev"."DEV"."int_positions"
WHERE closed_at IS NULL AND status <> 'PARTIALLY_CLOSED';

SELECT trader_id, trade_date, losses, wins, net_pnl_day
FROM "dev"."DEV"."int_trader_day_realized"
WHERE losses > wins
ORDER BY losses DESC
LIMIT 10;

SELECT T.name, R.* FROM "dev"."DEV"."int_trader_day_realized" AS R INNER JOIN "dev"."DEV"."traders" AS T ON T.trader_id = R.trader_id

SELECT side,
       count(*) FILTER (WHERE net_pnl > 0) AS wins,
       count(*) FILTER (WHERE net_pnl < 0) AS losses
FROM "dev"."DEV"."int_positions"
WHERE net_pnl IS NOT NULL
GROUP BY side;

SELECT trade_date, closed_trades, wins, gross_profit, gross_loss, profit_factor
FROM "dev"."DEV"."fct_trader_daily"
WHERE profit_factor = 0
ORDER BY closed_trades DESC
LIMIT 5;


SELECT count(*) FROM "dev"."DEV"."fct_trader_daily"
WHERE (profit_factor IS NULL) <> (gross_loss = 0);


SELECT win_rate, profit_factor, expectancy_usdt, expectancy_roi
FROM "dev"."DEV"."fct_trader_daily" LIMIT 1;


SELECT trader_name, position_seq, position_seq_desc, roi_on_margin, net_pnl
FROM "dev"."DEV"."int_trader_position_sequence"
WHERE trader_id = 4555302040718094637
ORDER BY position_seq DESC
LIMIT 3;

SELECT
    count(*) FILTER (WHERE expectancy_usdt IS NULL) AS null_rows,
    count(*) FILTER (
        WHERE closed_trades >= 5
          AND ABS(expectancy_usdt
                  - ((wins::DOUBLE / closed_trades) * avg_win
                     - (1 - wins::DOUBLE / closed_trades) * avg_loss)) > 0.000001
    ) AS mismatch_rows
FROM "dev"."DEV"."int_trader_day_realized";

SELECT
    trader_id,
    trade_date,
    closed_trades,
    wins,
    avg_win,
    avg_loss,
    win_rate,
    wins::DOUBLE / closed_trades AS win_rate_recalc,
    expectancy_usdt,
    (wins::DOUBLE / closed_trades) * avg_win
        - (1 - wins::DOUBLE / closed_trades) * avg_loss AS expected
FROM "dev"."DEV"."int_trader_day_realized"
WHERE closed_trades >= 5
  AND ABS(expectancy_usdt
          - ((wins::DOUBLE / closed_trades) * avg_win
             - (1 - wins::DOUBLE / closed_trades) * avg_loss)) > 0.000001
ORDER BY ABS(expectancy_usdt
             - ((wins::DOUBLE / closed_trades) * avg_win
                - (1 - wins::DOUBLE / closed_trades) * avg_loss)) DESC
LIMIT 5;

SELECT
    count(*) FILTER (WHERE expectancy_usdt IS NULL) AS nulls,
    count(*) FILTER (WHERE closed_trades < 5 AND expectancy_usdt <> 0) AS floor_breach,
    count(*) FILTER (WHERE closed_trades >= 5 AND expectancy_usdt IS NULL) AS missing_above_five
FROM "dev"."DEV"."int_trader_day_realized";

SET TimeZone='UTC';
SELECT
    SUM(t.r2d20_unrealized_pnl) AS pnl_total,
    SUM(n.r2d20_count) AS count_total
FROM "dev"."DEV"."int_unrealized_pnl_hourly" AS t
CROSS JOIN "dev"."DEV"."int_open_position_counts_all_hourly" AS n ON t.time = n.time;


SET TimeZone='UTC';

SELECT SUM(v) AS pnl_total
FROM (
    UNPIVOT "dev"."DEV"."int_unrealized_pnl_hourly"
    ON COLUMNS(* EXCLUDE (time, missing_marks))
    INTO NAME trader_col VALUE v
);

SELECT SUM(v) AS count_total
FROM (
    UNPIVOT "dev"."DEV"."int_open_position_counts_all_hourly"
    ON COLUMNS(* EXCLUDE (time))
    INTO NAME trader_col VALUE v
);

SELECT
    (SELECT count(*) FROM "dev"."DEV"."int_unrealized_pnl_hourly") AS pnl_rows,
    (SELECT count(*) FROM "dev"."DEV"."int_open_position_counts_all_hourly") AS count_rows,
    (SELECT count(*) FROM "dev"."DEV"."int_unrealized_pnl_hourly" WHERE missing_marks > 0) AS hours_with_gaps;

SELECT T.name, p.net_pnl FROM "dev"."DEV"."int_positions" AS P INNER JOIN "dev"."DEV"."traders" AS T ON P.trader_id = T.trader_id

SET TimeZone='UTC';

WITH last_row AS (
    SELECT * FROM "dev"."DEV"."mart_cumul_net_pnl_left_aligned"
    WHERE seq = (SELECT MAX(seq) FROM "dev"."DEV"."mart_cumul_net_pnl_left_aligned")
)
SELECT trader_col, v, s.net_pnl_total
FROM (
    UNPIVOT last_row ON COLUMNS(* EXCLUDE (seq)) INTO NAME trader_col VALUE v
) u
JOIN "dev"."DEV"."stg_traders" t ON t.name = trader_col
JOIN "dev"."DEV"."fct_trader_summary" s ON s.trader_id = t.trader_id
WHERE ABS(v - s.net_pnl_total) > 0.001;

SELECT trader_col, COUNT(v) AS non_null
FROM (UNPIVOT "dev"."DEV"."mart_cumul_ret_notional_left_aligned"
      ON COLUMNS(* EXCLUDE (seq)) INTO NAME trader_col VALUE v)
GROUP BY trader_col HAVING COUNT(v) = 0;

SET TimeZone='UTC';

WITH counts AS (
    SELECT COALESCE(trader_name, '') AS trader_col, COUNT(*) AS n
    FROM "dev"."DEV"."int_trader_position_sequence"
    GROUP BY 1
),
cells AS (
    SELECT trader_col, COUNT(v) AS non_null
    FROM (
        UNPIVOT "dev"."DEV"."mart_cumul_ret_notional_left_aligned"
        ON COLUMNS(* EXCLUDE (seq))
        INTO NAME trader_col VALUE v
    )
    GROUP BY trader_col
)
SELECT c.trader_col, c.non_null, n.n
FROM cells c
JOIN counts n USING (trader_col)
WHERE c.non_null <> n.n;

WITH u AS (
    SELECT trader_col, seq, v
    FROM (
        UNPIVOT "dev"."DEV"."mart_cumul_net_pnl_left_aligned"
        ON COLUMNS(* EXCLUDE (seq))
        INTO NAME trader_col VALUE v
    )
),
lasts AS (
    SELECT trader_col, MAX(seq) FILTER (WHERE v IS NOT NULL) AS last_seq FROM u GROUP BY 1
)
SELECT u.trader_col, u.v, s.net_pnl_total
FROM u
JOIN lasts l ON l.trader_col = u.trader_col AND l.last_seq = u.seq
JOIN "dev"."DEV"."stg_traders" t ON t.name = u.trader_col
JOIN "dev"."DEV"."fct_trader_summary" s ON s.trader_id = t.trader_id
WHERE ABS(u.v - s.net_pnl_total) > 0.001;

SET TimeZone='UTC';

SELECT min(time), max(time), count(*) FROM "dev"."DEV"."int_unrealized_pnl_hourly";

SELECT min(opened_at) FROM "dev"."DEV"."int_positions";

SELECT count(*) FROM (
    SELECT time FROM (
        UNPIVOT "dev"."DEV"."int_unrealized_pnl_hourly"
        ON COLUMNS(* EXCLUDE (time)) INTO NAME c VALUE v
    )
    GROUP BY time HAVING COUNT(v) = 0
);

SET TimeZone='UTC';

SELECT time, count(v) AS non_zero
FROM (
    UNPIVOT "dev"."DEV"."int_unrealized_pnl_hourly"
    ON COLUMNS(* EXCLUDE (time)) INTO NAME c VALUE v
)
GROUP BY time
HAVING count(v) = 0
ORDER BY time;
