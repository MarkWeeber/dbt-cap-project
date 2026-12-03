{#
dbt_project/tests/assert_session_timezone_is_utc.sql

The whole date arithmetic assumes a UTC session. Fail loudly instead of
producing silently shifted dates.
#}

SELECT current_setting('TimeZone') AS timezone
WHERE current_setting('TimeZone') <> 'UTC'
