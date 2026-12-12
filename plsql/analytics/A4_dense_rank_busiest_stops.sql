-- =============================================================================
-- Name     : NDAMUKUNDA Gasana Elie
-- Student  : 20251SEN096 | Group C
-- Project  : Smart-Tega: Bus Overcrowding and Peak-Demand Monitor
-- Phase V  | Analytics (window functions)
-- Analysis : A4  DENSE_RANK() with PARTITION BY
-- Question : For each operator, which stops are served by the most buses per
--            day according to the official timetable (GTFS)?
-- Data     : GTFS (TRIP_STOP, TRIP_FREQUENCY, TRIP, ROUTE, AGENCY, STOP).
--            Has results now, no survey needed.
-- Reading  : buses_per_day = scheduled runs through the stop
--            (each frequency window / headway, summed over all trips).
--            Rank 1 per operator = that operator's busiest stop.
-- Decision : where to count passengers first, and where shelters, staff and
--            boarding space matter most.
-- Run as   : GASANA_ADMIN in c_20251sen096_gasana_stega_db
-- =============================================================================
SELECT SYS_CONTEXT('USERENV','CON_NAME') AS pdb_name FROM dual;

COLUMN operator  FORMAT A14
COLUMN stop_name FORMAT A30
SELECT *
FROM (
  SELECT operator,
         stop_name,
         routes,
         buses_per_day,
         DENSE_RANK() OVER (PARTITION BY operator
                            ORDER BY buses_per_day DESC)    AS rank_in_operator
  FROM (
    SELECT a.agency_name                       AS operator,
           NVL(s.stop_name, '(unnamed)')       AS stop_name,
           COUNT(DISTINCT r.route_id)          AS routes,
           SUM(FLOOR(
                 ( EXTRACT(HOUR   FROM f.end_time - f.start_time) * 3600
                 + EXTRACT(MINUTE FROM f.end_time - f.start_time) * 60
                 + EXTRACT(SECOND FROM f.end_time - f.start_time) )
                 / f.headway_secs))            AS buses_per_day
    FROM   trip_stop      ts
    JOIN   trip           t ON t.trip_id   = ts.trip_id
    JOIN   trip_frequency f ON f.trip_id   = t.trip_id
    JOIN   route          r ON r.route_id  = t.route_id
    JOIN   agency         a ON a.agency_id = r.agency_id
    JOIN   stop           s ON s.stop_id   = ts.stop_id
    WHERE  t.service_id = 0          -- weekday service
    GROUP  BY a.agency_name, s.stop_id, s.stop_name
  )
)
WHERE rank_in_operator <= 3
ORDER BY operator, rank_in_operator, stop_name;
