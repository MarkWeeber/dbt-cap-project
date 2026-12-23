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


-- 1. доля net PnL от верхних 5% сделок, по трейдеру
WITH ranked AS (
    SELECT trader_id, net_pnl,
           ROW_NUMBER() OVER (PARTITION BY trader_id ORDER BY net_pnl DESC) AS rn,
           COUNT(*) OVER (PARTITION BY trader_id) AS n
    FROM "dev"."DEV"."int_positions"
)
SELECT trader_id,
       SUM(CASE WHEN rn <= GREATEST(1, CEIL(n * 0.05)) THEN net_pnl ELSE 0 END)
         / NULLIF(SUM(net_pnl), 0) AS top5_share
FROM ranked GROUP BY trader_id ORDER BY top5_share DESC;
trader_id	top5_share
4555302040718094637	1.48248739648282
4555301967502323994	1.118686072151387
4555301969096159497	1.0183605489107974
4955029275045319425	1.0000003804136206
4555301968542511548	1
5102086209995681280	1
4752095507319565057	1
5278208878400856832	0.9243667985196418
4555301986745790724	0.6387962795458659
5262444659583337729	0.6077266416664676
4555302174398951764	0.561128451298385
5076852884617134848	0.5464058429420773
5242447761893089792	0.4284591034948405
4604577706294771456	-0.018235958837176814
5231135275569528577	-0.058464945166102775
5132388877263187456	-0.06466892562285526
5275029255409455873	-0.48300619210256013
4555302086872215859	-0.5090922919057749


-- 2. recovery factor
SELECT trader_id, net_pnl_total, max_drawdown, recovery_factor
FROM "dev"."DEV"."fct_trader_summary" ORDER BY recovery_factor NULLS LAST;
trader_id	net_pnl_total	max_drawdown	recovery_factor
4555301968542511548	-5109.81832698	-5109.81832698	-1
4604577706294771456	-130232.44968168999	-132607.36327335	-0.9820906355949143
5231135275569528577	-45332.858808130004	-46445.978085530005	-0.9760341083710155
5132388877263187456	-133258.60101539	-137683.02418896	-0.9678651511351335
4555302086872215859	-309616.12181271	-338462.79581091	-0.9147715070748401
5275029255409455873	-9774.41103121	-12228.805271199999	-0.7992940286840342
4555302040718094637	4660.019680680002	-7158.145724949999	0.6510093339448678
4555301969096159497	40426.8202147	-49941.86599305	0.8094775677850297
4555301967502323994	57214.63866930001	-24571.98290829	2.3284502061897965
5076852884617134848	67922.11857016	-17646.101510059998	3.84912885894019
4555302174398951764	113277.15850079001	-23076.43889187	4.908779861207199
5262444659583337729	27170.61184746	-676.7474450299997	40.148820726254165
4955029275045319425	35784.18138323	-0.01361279	2628717.653267993
4555301986745790724	2356.05825311	0	NULL
4752095507319565057	58.67806	0	NULL
5102086209995681280	6994.76951594	0	NULL
5242447761893089792	2009.8181584099998	0	NULL
5278208878400856832	45571.41758405	0	NULL


-- 3. издержки
SELECT trader_id,
       SUM(fees_total + funding_total) / NULLIF(SUM(gross_profit), 0) AS cost_share
FROM "dev"."DEV"."fct_trader_daily" GROUP BY trader_id ORDER BY cost_share DESC;
trader_id	cost_share
4604577706294771456	2.191043069751253
5132388877263187456	0.4074975219943992
4555302086872215859	0.37023187680550074
5231135275569528577	0.3620861641012607
4752095507319565057	0.30968883429343097
5262444659583337729	0.29063143746576964
5242447761893089792	0.2671724297260824
4555302040718094637	0.1860244653313214
5275029255409455873	0.16088776721613096
4555302174398951764	0.07860652578381622
5102086209995681280	0.0678323348651807
4555301969096159497	0.04031457770543047
5076852884617134848	0.02495473423758429
5278208878400856832	0.004516462830465865
4555301967502323994	-0.03502452264290093
4955029275045319425	-0.10971597806284784
4555301986745790724	-0.25507651967293765
4555301968542511548	NULL


-- 4. ликвидации
SELECT trader_id, SUM(liquidations) AS liqs
FROM "dev"."DEV"."fct_trader_daily" GROUP BY trader_id HAVING SUM(liquidations) > 0;
trader_id	liqs
5231135275569528577	2
4555302086872215859	20