--- trying to look with human eyes to find insights for analysis

-- getting all positions with trader name
SELECT t.name, p.* FROM "dev"."DEV"."int_positions" AS p
INNER JOIN "dev"."DEV"."traders" AS t ON
p.trader_id = t.trader_id

-- getting daily trade metrics with trader name
SELECT t.name, p.* FROM "dev"."DEV"."int_trader_day_realized" AS p
INNER JOIN "dev"."DEV"."traders" AS t ON
p.trader_id = t.trader_id

-- getting same trade metrics as above but with some aggregation
SELECT t.name, p.* FROM "dev"."DEV"."fct_trader_daily" AS p
INNER JOIN "dev"."DEV"."traders" AS t ON
p.trader_id = t.trader_id

-- getting sumary metrics per trader
SSELECT t.name, p.* FROM "dev"."DEV"."fct_trader_summary" AS p
INNER JOIN "dev"."DEV"."traders" AS t ON
p.trader_id = t.trader_id

-- getting unrealized pnl
SELECT * FROM "dev"."DEV"."int_unrealized_pnl_hourly"