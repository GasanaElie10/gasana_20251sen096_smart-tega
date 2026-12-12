-- =============================================================================
-- Smart-Tega | Phase IV | Task 10: test queries (joins, GROUP BY, subqueries, views)
-- Run as: GASANA_ADMIN in c_20251sen096_gasana_stega_db (after 07)
-- =============================================================================
SELECT USER AS username,
       SYS_CONTEXT('USERENV','CON_NAME') AS pdb_name
FROM   dual;

-- Q1  JOIN (4 tables): route 101's first trip, stop by stop, with operator and fare
COLUMN operator  FORMAT A13
COLUMN stop_name FORMAT A20
SELECT a.agency_name AS operator, r.route_id, f.price AS fare_rwf,
       ts.stop_sequence, s.stop_name,
       LPAD(EXTRACT(HOUR FROM ts.arrival_time),2,'0') || ':' ||
       LPAD(EXTRACT(MINUTE FROM ts.arrival_time),2,'0') AS arrival
FROM   route r
JOIN   agency    a  ON a.agency_id = r.agency_id
LEFT JOIN fare   f  ON f.fare_id   = r.fare_id
JOIN   trip      t  ON t.route_id  = r.route_id
JOIN   trip_stop ts ON ts.trip_id  = t.trip_id
JOIN   stop      s  ON s.stop_id   = ts.stop_id
WHERE  r.route_id = 101
AND    t.trip_id  = (SELECT MIN(trip_id) FROM trip WHERE route_id = 101)
ORDER  BY ts.stop_sequence;

-- Q2  GROUP BY: routes and trips per operator
SELECT a.agency_name AS operator,
       COUNT(DISTINCT r.route_id) AS routes,
       COUNT(t.trip_id)           AS trips
FROM   agency a
JOIN   route  r ON r.agency_id = a.agency_id
JOIN   trip   t ON t.route_id  = r.route_id
GROUP  BY a.agency_name
ORDER  BY trips DESC;

-- Q3  GROUP BY + HAVING: the 10 busiest named stops (most trips call there)
SELECT s.stop_name, COUNT(DISTINCT ts.trip_id) AS trips_calling
FROM   trip_stop ts
JOIN   stop s ON s.stop_id = ts.stop_id
WHERE  s.stop_name IS NOT NULL
GROUP  BY s.stop_name
HAVING COUNT(DISTINCT ts.trip_id) >= 5
ORDER  BY trips_calling DESC
FETCH FIRST 10 ROWS ONLY;

-- Q4  SUBQUERY: routes whose fare is above the average fare
COLUMN long_name FORMAT A32
SELECT r.route_id, r.long_name, f.price AS fare_rwf
FROM   route r
JOIN   fare  f ON f.fare_id = r.fare_id
WHERE  f.price > (SELECT AVG(price) FROM fare)
ORDER  BY f.price DESC
FETCH FIRST 10 ROWS ONLY;

-- Q5  SUBQUERY (NOT EXISTS): stops that no trip uses
SELECT COUNT(*) AS stops_without_trips
FROM   stop s
WHERE  NOT EXISTS (SELECT 1 FROM trip_stop ts WHERE ts.stop_id = s.stop_id);

COLUMN route_name FORMAT A30
-- Q6  VIEW (summary): the 10 routes with the most frequent buses
SELECT * FROM vw_route_summary
ORDER  BY best_headway_min, route_id
FETCH FIRST 10 ROWS ONLY;
