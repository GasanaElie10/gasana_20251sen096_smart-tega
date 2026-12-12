-- =============================================================================
-- Name     : NDAMUKUNDA Gasana Elie
-- Student  : 20251SEN096 | Group C
-- Project  : Smart-Tega: Bus Overcrowding and Peak-Demand Monitor
-- Phase V  | Analytics (window functions)
-- Analysis : A5  LAG() + RANK()
-- Question : On route 101, which stop-to-stop sections take the longest
--            according to the timetable?
-- Data     : GTFS (TRIP_STOP, TRIP, STOP) for the route 101 trips.
--            Has results now, no survey needed.
-- Reading  : minutes = arrival at this stop - arrival at the previous stop
--            (LAG). slow_rank 1 = the longest section in that direction.
-- Decision : long sections keep passengers on board longer, so a crowded bus
--            stays crowded there; compare with A2/A3 after the survey to see
--            if the crowded part of the route is also the slow part.
-- Run as   : GASANA_ADMIN in c_20251sen096_gasana_stega_db
-- =============================================================================
SELECT SYS_CONTEXT('USERENV','CON_NAME') AS pdb_name FROM dual;

COLUMN from_stop FORMAT A24
COLUMN to_stop   FORMAT A24
SELECT direction_id,
       trip_id,
       stop_sequence,
       from_stop,
       to_stop,
       minutes,
       RANK() OVER (PARTITION BY trip_id ORDER BY minutes DESC) AS slow_rank
FROM (
  SELECT t.direction_id,
         ts.trip_id,
         ts.stop_sequence,
         LAG(NVL(s.stop_name, '(unnamed)'))
           OVER (PARTITION BY ts.trip_id ORDER BY ts.stop_sequence) AS from_stop,
         NVL(s.stop_name, '(unnamed)')                              AS to_stop,
         ROUND(( EXTRACT(HOUR   FROM ts.arrival_time - LAG(ts.arrival_time)
                   OVER (PARTITION BY ts.trip_id ORDER BY ts.stop_sequence)) * 60
               + EXTRACT(MINUTE FROM ts.arrival_time - LAG(ts.arrival_time)
                   OVER (PARTITION BY ts.trip_id ORDER BY ts.stop_sequence))
               + EXTRACT(SECOND FROM ts.arrival_time - LAG(ts.arrival_time)
                   OVER (PARTITION BY ts.trip_id ORDER BY ts.stop_sequence)) / 60
               ), 1)                                                AS minutes
  FROM   trip_stop ts
  JOIN   trip      t ON t.trip_id = ts.trip_id
  JOIN   stop      s ON s.stop_id = ts.stop_id
  WHERE  ts.trip_id IN (24727494, 24729990)   -- route 101, one morning trip per direction
)
WHERE minutes IS NOT NULL
ORDER BY direction_id, slow_rank, stop_sequence;
