--- see the count of positions per trader
SELECT
    trad.name, COUNT(*) AS count_positions
FROM "dev"."DEV"."int_positions" AS pos
INNER JOIN "dev"."DEV"."traders" AS trad
ON pos.trader_id = trad.trader_id
GROUP BY trad.name
ORDER BY count_positions DESC

SELECT
    trad.name,
    pos.symbol,
    pos.opened_at,
    pos.closed_at,
    pos.updated_at
FROM "dev"."DEV"."int_positions" AS pos
INNER JOIN "dev"."DEV"."traders" AS trad
ON pos.trader_id = trad.trader_id
ORDER BY pos.opened_at DESC


--- get random rows from timeline
SELECT * FROM "dev"."DEV"."int_close_h1" USING SAMPLE 100 ROWS (reservoir);

---
SELECT * FROM "dev"."DEV"."int_open_position_counts_all_hourly"
WHERE time >= TIMESTAMPTZ '2026-09-01 00:00:00+00'
ORDER BY time DESC
