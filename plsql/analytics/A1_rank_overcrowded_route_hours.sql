-- =============================================================================
-- Name     : NDAMUKUNDA Gasana Elie
-- Student  : 20251SEN096 | Group C
-- Project  : Smart-Tega: Bus Overcrowding and Peak-Demand Monitor
-- Phase V  | Analytics (window functions)
-- Analysis : A1  RANK()
-- Question : Which route, in which direction and at which hour, has the most
--            overcrowded buses?
-- Data     : my route 101 counts (vw_stop_load). Empty until the survey is loaded.
-- Reading  : rank 1 = the route-hour with the highest peak occupancy.
--            peak_pct above 100 means people were standing beyond capacity.
-- Decision : add a bus (or a bigger bus) on the top-ranked route and hour first.
-- Run as   : GASANA_ADMIN in c_20251sen096_gasana_stega_db
-- =============================================================================
SELECT SYS_CONTEXT('USERENV','CON_NAME') AS pdb_name FROM dual;

SELECT RANK() OVER (ORDER BY MAX(occupancy_pct) DESC)  AS crowd_rank,
       route_id,
       direction_id,
       LPAD(hour_of_day, 2, '0') || ':00'               AS hour_start,
       COUNT(DISTINCT count_trip_id)                    AS rides_counted,
       MAX(load_after_stop)                             AS peak_load,
       MAX(capacity)                                    AS capacity,
       MAX(occupancy_pct)                               AS peak_pct,
       ROUND(AVG(occupancy_pct), 1)                     AS avg_pct
FROM   vw_stop_load
GROUP  BY route_id, direction_id, hour_of_day
ORDER  BY crowd_rank, route_id, direction_id;
