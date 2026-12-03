SET TimeZone='UTC';
--- testing fct_trader_daily correct avg_loss calculation

--- taking sample from int_positions
SELECT t.name, p.* FROM "dev"."DEV"."int_positions" AS p
INNER JOIN "dev"."DEV"."traders" AS t ON
p.trader_id = t.trader_id
WHERE t.name = 'r2d20'
AND CAST(p.closed_at AS DATE) = DATE '2026-07-03T00:00:00.000Z';

--- checking it on int_trader_day_realized
SELECT t.name, p.* FROM "dev"."DEV"."int_trader_day_realized" AS p
INNER JOIN "dev"."DEV"."traders" AS t ON
p.trader_id = t.trader_id
WHERE t.name = 'r2d20'
AND CAST(p.trade_date AS DATE) = DATE '2026-07-03T00:00:00.000Z';

--- checking it on fct_trader_daily
SELECT t.name, p.* FROM "dev"."DEV"."fct_trader_daily" AS p
INNER JOIN "dev"."DEV"."traders" AS t ON
p.trader_id = t.trader_id
WHERE t.name = 'r2d20'
AND CAST(p.trade_date AS DATE) = DATE '2026-07-03T00:00:00.000Z';


DESCRIBE "dev"."DEV"."int_trader_day_realized";


SELECT
    position_id,
    symbol,
    status,
    closed_at,
    updated_at,
    CAST(COALESCE(closed_at, CASE WHEN status = 'PARTIALLY_CLOSED' THEN updated_at END) AS DATE) AS d,
    net_pnl
FROM "dev"."DEV"."int_positions"
WHERE trader_id = 4555301967502323994
  AND CAST(COALESCE(closed_at, CASE WHEN status = 'PARTIALLY_CLOSED' THEN updated_at END) AS DATE) = DATE '2026-07-03'
ORDER BY closed_at NULLS FIRST;


SELECT status, count(*) AS n
FROM "dev"."DEV"."int_positions"
WHERE closed_at IS NULL
GROUP BY status;

SELECT current_setting('TimeZone');
