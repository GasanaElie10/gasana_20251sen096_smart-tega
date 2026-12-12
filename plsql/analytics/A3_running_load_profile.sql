-- =============================================================================
-- Name     : NDAMUKUNDA Gasana Elie
-- Student  : 20251SEN096 | Group C
-- Project  : Smart-Tega: Bus Overcrowding and Peak-Demand Monitor
-- Phase V  | Analytics (window functions)
-- Analysis : A3  SUM() OVER (running total)
-- Question : How full is the bus after every stop of a counted ride, from the
--            first stop to the last?
-- Data     : my route 101 counts (PASSENGER_COUNT + COUNT_TRIP + BUS_TYPE).
--            Empty until the survey is loaded.
-- Reading  : running_boarded / running_alighted add up stop after stop;
--            load = start load + running_boarded - running_alighted.
--            status shows where the bus goes over capacity (capacity comes
--            from BUS_TYPE, so no number is written in the query).
-- Decision : the section of the route where the bus is over capacity is the
--            section that needs more buses (or a short-turn service).
-- Run as   : GASANA_ADMIN in c_20251sen096_gasana_stega_db
-- =============================================================================
SELECT SYS_CONTEXT('USERENV','CON_NAME') AS pdb_name FROM dual;

SELECT x.*,
       CASE WHEN x.load > x.capacity THEN 'OVER CAPACITY'
            ELSE 'ok' END                                          AS status
FROM (
  SELECT ct.sheet_no,
         pc.stop_sequence,
         pc.boardings,
         pc.alightings,
         SUM(pc.boardings)  OVER (PARTITION BY pc.count_trip_id
                                  ORDER BY pc.stop_sequence
                                  ROWS UNBOUNDED PRECEDING)        AS running_boarded,
         SUM(pc.alightings) OVER (PARTITION BY pc.count_trip_id
                                  ORDER BY pc.stop_sequence
                                  ROWS UNBOUNDED PRECEDING)        AS running_alighted,
         ct.start_load
           + SUM(pc.boardings - pc.alightings)
               OVER (PARTITION BY pc.count_trip_id
                     ORDER BY pc.stop_sequence
                     ROWS UNBOUNDED PRECEDING)                     AS load,
         bt.seated_capacity + bt.standing_capacity                 AS capacity
  FROM   passenger_count pc
  JOIN   count_trip ct ON ct.count_trip_id = pc.count_trip_id
  JOIN   bus_type   bt ON bt.bus_type_id   = ct.bus_type_id
) x
ORDER BY x.sheet_no, x.stop_sequence;
