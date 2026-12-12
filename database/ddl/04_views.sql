-- =====================================================================
-- Name       : NDAMUKUNDA Gasana Elie
-- Student ID : 20251SEN096
-- Group      : C
-- Project    : Smart-Tega: Bus Overcrowding and Peak-Demand Monitor
-- Phase      : IV - Task 6: views
-- PDB        : c_20251sen096_gasana_stega_db
-- Run as     : GASANA_ADMIN (F5)
-- ---------------------------------------------------------------------
-- 5 views (the spec asks for at least 3):
--   1. vw_route_stops        REPORTING  joins 5 tables: the stop list of each trip
--   2. vw_route_summary      SUMMARY    GROUP BY route: trips, stops, fare, best headway
--   3. vw_stop_load          REPORTING  passengers on board after every counted stop
--   4. vw_route_hour_load    SUMMARY    GROUP BY route + hour: how full the buses are
--   5. vw_open_overload_alerts PROTECTED  WITH READ ONLY: open alerts for the dashboard
-- Views 1-2 show GTFS data; views 3-5 fill up when the survey counts are loaded.
-- Power BI (Phase VII) reads only these views, never the tables.
-- =====================================================================

SELECT USER AS username,
       SYS_CONTEXT('USERENV','CON_NAME') AS pdb_name,
       TO_CHAR(SYSDATE,'YYYY-MM-DD HH24:MI:SS') AS run_at
FROM   dual;

-- ---------------------------------------------------------------------
-- 1. REPORTING VIEW: route -> trip -> stops in order, in one readable row
-- Purpose: answer "where does route 101 stop, and when?" without
-- writing a 5-table join every time.
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_route_stops AS
SELECT r.route_id,
       r.long_name                     AS route_name,
       a.agency_name                   AS operator,
       t.trip_id,
       t.direction_id,
       ts.stop_sequence,
       NVL(s.stop_name, '(unnamed)')   AS stop_name,
       TO_CHAR(TRUNC(SYSDATE) + ts.arrival_time, 'HH24:MI') AS arrival,
       s.latitude,
       s.longitude
FROM   route     r
JOIN   agency    a  ON a.agency_id = r.agency_id
JOIN   trip      t  ON t.route_id  = r.route_id
JOIN   trip_stop ts ON ts.trip_id  = t.trip_id
JOIN   stop      s  ON s.stop_id   = ts.stop_id;

-- ---------------------------------------------------------------------
-- 2. SUMMARY VIEW (GROUP BY): one row per route
-- Purpose: compare routes: how many trips and stops, the fare, and the
-- shortest time between buses (best headway) in minutes.
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_route_summary AS
SELECT r.route_id,
       r.long_name                           AS route_name,
       a.agency_name                         AS operator,
       f.price                               AS fare_rwf,
       COUNT(DISTINCT t.trip_id)             AS trips,
       COUNT(DISTINCT ts.stop_id)            AS distinct_stops,
       MIN(tf.headway_secs) / 60             AS best_headway_min
FROM   route r
JOIN   agency         a  ON a.agency_id = r.agency_id
LEFT JOIN fare        f  ON f.fare_id   = r.fare_id
LEFT JOIN trip        t  ON t.route_id  = r.route_id
LEFT JOIN trip_stop   ts ON ts.trip_id  = t.trip_id
LEFT JOIN trip_frequency tf ON tf.trip_id = t.trip_id
GROUP  BY r.route_id, r.long_name, a.agency_name, f.price;

-- ---------------------------------------------------------------------
-- 3. REPORTING VIEW: load on board after every counted stop
-- load = people on board at start + running total of (on - off).
-- The analytic SUM ... OVER adds up the stops in order for each ride.
-- Purpose: the core number of the project; the dashboard heatmap uses it.
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_stop_load AS
SELECT x.*,
       ROUND(100 * x.load_after_stop / x.capacity, 1) AS occupancy_pct
FROM (
  SELECT ct.count_trip_id,
         ct.sheet_no,
         ct.count_date,
         EXTRACT(HOUR FROM ct.start_time)            AS hour_of_day,
         t.route_id,
         t.direction_id,
         pc.stop_sequence,
         NVL(s.stop_name, '(unnamed)')               AS stop_name,
         pc.boardings,
         pc.alightings,
         ct.start_load
           + SUM(pc.boardings - pc.alightings)
               OVER (PARTITION BY pc.count_trip_id
                     ORDER BY pc.stop_sequence
                     ROWS UNBOUNDED PRECEDING)       AS load_after_stop,
         bt.seated_capacity + bt.standing_capacity   AS capacity
  FROM   passenger_count pc
  JOIN   count_trip ct ON ct.count_trip_id = pc.count_trip_id
  JOIN   trip       t  ON t.trip_id        = ct.trip_id
  JOIN   bus_type   bt ON bt.bus_type_id   = ct.bus_type_id
  JOIN   stop       s  ON s.stop_id        = pc.stop_id
) x;

-- ---------------------------------------------------------------------
-- 4. SUMMARY VIEW (GROUP BY): how full buses are per route and hour
-- Purpose: the peak-demand answer: which route, at which hour, is
-- overloaded, and how often. Used by the nightly report.
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_route_hour_load AS
SELECT route_id,
       direction_id,
       hour_of_day,
       COUNT(DISTINCT count_trip_id)                       AS counted_rides,
       ROUND(AVG(occupancy_pct), 1)                        AS avg_occupancy_pct,
       MAX(load_after_stop)                                AS max_load,
       SUM(CASE WHEN load_after_stop > capacity THEN 1 ELSE 0 END) AS stops_over_capacity
FROM   vw_stop_load
GROUP  BY route_id, direction_id, hour_of_day;

-- ---------------------------------------------------------------------
-- 5. PROTECTED VIEW: WITH READ ONLY
-- Purpose: the list of open overload alerts that the dashboard shows.
-- Why READ ONLY (not CHECK OPTION): alerts are created only by the
-- trigger. Nobody may insert, change or delete them through this view;
-- CHECK OPTION would still allow some updates.
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_open_overload_alerts AS
SELECT oa.alert_id,
       t.route_id,
       ct.count_date,
       oa.stop_sequence,
       NVL(s.stop_name, '(unnamed)')    AS stop_name,
       oa.passenger_load,
       oa.capacity,
       oa.passenger_load - oa.capacity  AS over_by,
       oa.created_at
FROM   overload_alert  oa
JOIN   count_trip      ct ON ct.count_trip_id = oa.count_trip_id
JOIN   trip            t  ON t.trip_id        = ct.trip_id
JOIN   passenger_count pc ON pc.count_trip_id = oa.count_trip_id
                         AND pc.stop_sequence = oa.stop_sequence
JOIN   stop            s  ON s.stop_id        = pc.stop_id
WHERE  oa.status = 'OPEN'
WITH READ ONLY;

-- ---------------------------------------------------------------------
-- Proof: the 5 views exist and are VALID
-- ---------------------------------------------------------------------
SET PAGESIZE 200 LINESIZE 160
COLUMN object_name FORMAT A26
SELECT object_name, object_type, status,
       TO_CHAR(last_ddl_time, 'YYYY-MM-DD HH24:MI') AS created
FROM   user_objects
WHERE  object_type = 'VIEW'
ORDER  BY object_name;

-- Proof: the protected view refuses changes.
-- EXPECTED ERROR: ORA-42399: cannot perform a DML operation on a read-only view
UPDATE vw_open_overload_alerts SET passenger_load = 0;

-- ---------------------------------------------------------------------
-- Query each view (the tables are empty until the load in Task 9;
-- run these again after the load and take the result screenshots)
-- ---------------------------------------------------------------------
SELECT * FROM vw_route_stops WHERE route_id = 101 AND ROWNUM <= 15;
SELECT * FROM vw_route_summary ORDER BY trips DESC FETCH FIRST 10 ROWS ONLY;
SELECT * FROM vw_stop_load FETCH FIRST 15 ROWS ONLY;
SELECT * FROM vw_route_hour_load ORDER BY avg_occupancy_pct DESC;
SELECT * FROM vw_open_overload_alerts;
