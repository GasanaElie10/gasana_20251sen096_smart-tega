-- =============================================================================
-- Name     : NDAMUKUNDA Gasana Elie
-- Student  : 20251SEN096 | Group C
-- Project  : Smart-Tega: Bus Overcrowding and Peak-Demand Monitor
-- Phase VII | Live demonstration (Task 6)
-- Purpose  : Run the demo in order: PDB name, one procedure, one function,
--            a denied action and its audit row.
-- Run as   : GASANA_ADMIN in c_20251sen096_gasana_stega_db
-- =============================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 160

-- STEP 1: show the PDB and the user ------------------------------------------
SELECT SYS_CONTEXT('USERENV','CON_NAME') AS pdb_name,
       USER                              AS username,
       TO_CHAR(SYSDATE, 'Day DD-MON-YYYY') AS today
FROM   dual;

-- STEP 2: one procedure - the peak report (explicit cursor) --------------------
-- Ranks route x hour by how full the bus was and says where to add a bus.
DECLARE
  v_rows PLS_INTEGER;
BEGIN
  pkg_smart_tega.peak_report(DATE '2026-12-13', DATE '2026-12-13', 5, v_rows);
  DBMS_OUTPUT.PUT_LINE('Rows shown: ' || v_rows);
END;
/

-- STEP 3: one function - passengers on board and % full ----------------------
-- Counted trip 61 = sheet 1, route 101 at 07:20; stop 7 = Mironko.
SELECT fn_bus_load(61, 7)                                       AS load_after_stop_7,
       fn_bus_capacity(61)                                      AS capacity,
       fn_occupancy_pct(fn_bus_load(61, 7), fn_bus_capacity(61)) AS occupancy_pct
FROM   dual;

-- The same numbers in the table, and the alerts the trigger raised
SELECT stop_sequence, stop_name, boardings, alightings,
       load_after_stop, capacity, occupancy_pct
FROM   vw_stop_load
WHERE  count_trip_id = 61
ORDER  BY stop_sequence;

SELECT alert_id, route_id, stop_name, passenger_load, capacity, over_by
FROM   vw_open_overload_alerts
ORDER  BY over_by DESC;

-- STEP 4: a denied action on a weekday ---------------------------------------
-- This UPDATE changes nothing (boardings = boardings), but on a weekday or a
-- public holiday the trigger must DENY it with a clear message.
UPDATE passenger_count
SET    boardings = boardings
WHERE  count_trip_id = 61
AND    stop_sequence = 1;

ROLLBACK;

-- STEP 5: the denied attempt is still in the audit log -----------------------
SELECT audit_id,
       username,
       TO_CHAR(action_time, 'YYYY-MM-DD HH24:MI:SS') AS action_time,
       table_name,
       action,
       status,
       SUBSTR(details, 1, 80) AS details
FROM   audit_log
ORDER  BY audit_id DESC
FETCH FIRST 5 ROWS ONLY;
