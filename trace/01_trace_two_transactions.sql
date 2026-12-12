-- =============================================================================
-- Name     : NDAMUKUNDA Gasana Elie
-- Student  : 20251SEN096 | Group C
-- Project  : Smart-Tega: Bus Overcrowding and Peak-Demand Monitor
-- Phase VI | Task 5: SQL Trace on two transactions
-- The same job is done twice: save one counting sheet of route 101
-- (14 stops, towards town), and each run is traced in its own trace file.
--   Transaction A (ROW BY ROW): prc_start_count_trip, then prc_record_count
--                               called 14 times, one stop at a time
--   Transaction B (BULK)      : pkg_smart_tega.load_survey_sheet, which reads
--                               all 14 stops with BULK COLLECT and saves them
--                               with one FORALL
-- Both end with ROLLBACK, so no data stays (the audit rows stay: evidence).
-- A test Saturday is used so the weekday rule lets the inserts through.
-- After running: format both trace files with TKPROF (see 02_run_tkprof.ps1).
-- Run as   : GASANA_ADMIN in c_20251sen096_gasana_stega_db
-- =============================================================================
SET SERVEROUTPUT ON

SELECT USER AS username,
       SYS_CONTEXT('USERENV','CON_NAME') AS pdb_name,
       TO_CHAR(SYSDATE,'YYYY-MM-DD HH24:MI:SS') AS run_at
FROM   dual;

BEGIN pkg_rule_clock.set_test_date(DATE '2026-12-19'); END;
/

-- the bus type used by both transactions (not traced)
INSERT INTO bus_type (bus_type_id, type_name, seated_capacity, standing_capacity)
VALUES (902, 'TRACE coaster', 29, 10);

-- the same sheet for transaction B, in the survey staging table (not traced)
INSERT INTO stg_survey (sheet_no, survey_date, trip_start_time, route_id, direction_id,
                        bus_type, capacity_seated, capacity_standing, start_load,
                        weather, stop_sequence, boardings, alightings)
SELECT '8802', '2026-12-19', '07:10', '101', '1', 'TRACE coaster', '29', '10', '4', 'dry',
       TO_CHAR(stop_sequence),
       TO_CHAR(CASE WHEN stop_sequence <= 4 THEN 12 ELSE 1 END),
       TO_CHAR(CASE WHEN stop_sequence >  6 THEN 6  ELSE 0 END)
FROM   trip_stop WHERE trip_id = 24727494;

-- =========================== TRANSACTION A ==================================
ALTER SESSION SET TRACEFILE_IDENTIFIER = 'TXN_A_ROW_BY_ROW';
ALTER SESSION SET STATISTICS_LEVEL = ALL;
EXEC DBMS_SESSION.SESSION_TRACE_ENABLE(waits => TRUE, binds => FALSE);

DECLARE
  v_id    count_trip.count_trip_id%TYPE;
  v_load  NUMBER;
  v_pct   NUMBER;
BEGIN
  prc_start_count_trip(24727494, 'TRACE coaster', 8801, DATE '2026-12-19',
                       INTERVAL '0 07:10:00' DAY TO SECOND, 4, 'dry', v_id);
  v_load := 4;
  FOR r IN (SELECT stop_sequence FROM trip_stop
            WHERE trip_id = 24727494 ORDER BY stop_sequence) LOOP
    prc_record_count(v_id, r.stop_sequence,
                     CASE WHEN r.stop_sequence <= 4 THEN 12 ELSE 1 END,
                     CASE WHEN r.stop_sequence >  6 THEN 6  ELSE 0 END,
                     p_load => v_load, p_occupancy_pct => v_pct);
  END LOOP;
  DBMS_OUTPUT.PUT_LINE('Transaction A: 14 stops saved one by one, final load ' || v_load);
END;
/
ROLLBACK;

EXEC DBMS_SESSION.SESSION_TRACE_DISABLE;
SELECT value AS trace_file_a FROM v$diag_info WHERE name = 'Default Trace File';

-- =========================== TRANSACTION B ==================================
-- the bus type and staging rows were removed by the ROLLBACK above: add again
INSERT INTO bus_type (bus_type_id, type_name, seated_capacity, standing_capacity)
VALUES (902, 'TRACE coaster', 29, 10);
INSERT INTO stg_survey (sheet_no, survey_date, trip_start_time, route_id, direction_id,
                        bus_type, capacity_seated, capacity_standing, start_load,
                        weather, stop_sequence, boardings, alightings)
SELECT '8802', '2026-12-19', '07:10', '101', '1', 'TRACE coaster', '29', '10', '4', 'dry',
       TO_CHAR(stop_sequence),
       TO_CHAR(CASE WHEN stop_sequence <= 4 THEN 12 ELSE 1 END),
       TO_CHAR(CASE WHEN stop_sequence >  6 THEN 6  ELSE 0 END)
FROM   trip_stop WHERE trip_id = 24727494;

ALTER SESSION SET TRACEFILE_IDENTIFIER = 'TXN_B_BULK';
EXEC DBMS_SESSION.SESSION_TRACE_ENABLE(waits => TRUE, binds => FALSE);

DECLARE
  v_id    count_trip.count_trip_id%TYPE;
  v_rows  PLS_INTEGER;
BEGIN
  pkg_smart_tega.load_survey_sheet(8802, v_id, v_rows);
  DBMS_OUTPUT.PUT_LINE('Transaction B: ' || v_rows || ' stops saved with one FORALL');
END;
/
ROLLBACK;

EXEC DBMS_SESSION.SESSION_TRACE_DISABLE;
SELECT value AS trace_file_b FROM v$diag_info WHERE name = 'Default Trace File';

BEGIN pkg_rule_clock.clear_test_date; END;
/

-- nothing of the two transactions stayed
SELECT (SELECT COUNT(*) FROM count_trip WHERE sheet_no IN (8801, 8802))
     + (SELECT COUNT(*) FROM bus_type   WHERE bus_type_id = 902)
     + (SELECT COUNT(*) FROM stg_survey WHERE sheet_no = '8802') AS rows_left
FROM dual;
