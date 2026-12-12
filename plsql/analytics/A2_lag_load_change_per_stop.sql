-- =============================================================================
-- Name     : NDAMUKUNDA Gasana Elie
-- Student  : 20251SEN096 | Group C
-- Project  : Smart-Tega: Bus Overcrowding and Peak-Demand Monitor
-- Phase V  | Analytics (window functions)
-- Analysis : A2  LAG()
-- Question : At which stops does the crowd build up, i.e. where does the load
--            jump the most compared with the previous stop?
-- Data     : my route 101 counts (vw_stop_load). Empty until the survey is loaded.
-- Reading  : load_change = load after this stop - load after the previous stop.
--            A big positive number = many people boarded here and few left.
-- Decision : the stops with the biggest jumps are where an extra pick-up or a
--            short-turn bus would relieve the crowding.
-- Run as   : GASANA_ADMIN in c_20251sen096_gasana_stega_db
-- =============================================================================
SELECT SYS_CONTEXT('USERENV','CON_NAME') AS pdb_name FROM dual;

SELECT sheet_no,
       count_date,
       LPAD(hour_of_day, 2, '0') || ':00'                          AS hour_start,
       stop_sequence,
       stop_name,
       boardings,
       alightings,
       LAG(load_after_stop) OVER (PARTITION BY count_trip_id
                                  ORDER BY stop_sequence)          AS load_before,
       load_after_stop,
       load_after_stop
         - LAG(load_after_stop) OVER (PARTITION BY count_trip_id
                                      ORDER BY stop_sequence)      AS load_change,
       occupancy_pct
FROM   vw_stop_load
ORDER  BY sheet_no, stop_sequence;
