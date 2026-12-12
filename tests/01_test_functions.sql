-- =============================================================================
-- Name     : NDAMUKUNDA Gasana Elie
-- Student  : 20251SEN096 | Group C
-- Project  : Smart-Tega: Bus Overcrowding and Peak-Demand Monitor
-- Phase V  | Test 01: the 4 functions (normal, edge and invalid inputs)
-- How      : test rows are added (a 70-place bus, 5 on board at the start,
--            route 101 trip 22907888), every function is called, and each
--            line prints  TEST | TYPE | WHAT | EXPECTED | ACTUAL | PASS/FAIL.
--            Everything is undone with ROLLBACK at the end.
-- Run as   : GASANA_ADMIN in c_20251sen096_gasana_stega_db
-- =============================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED

SELECT USER AS username,
       SYS_CONTEXT('USERENV','CON_NAME') AS pdb_name,
       TO_CHAR(SYSDATE,'YYYY-MM-DD HH24:MI:SS') AS run_at
FROM   dual;

-- Phase VI rule: changes are refused on weekdays and holidays. These tests
-- add rows, so they run on a test weekend (Sat 19 Dec 2026). The audit log
-- marks every attempt with [TEST DATE]. Cleared at the end of the script.
BEGIN pkg_rule_clock.set_test_date(DATE '2026-12-19'); END;
/

-- Test data: 1 bus (30 seated + 40 standing), 1 counted trip with 5 on board,
-- stop 1: 50 on, stop 2: 30 on, stop 3: 12 off  ->  loads 55, 85, 73
INSERT INTO bus_type (bus_type_id, type_name, seated_capacity, standing_capacity)
VALUES (900, 'TEST big', 30, 40);
INSERT INTO count_trip (count_trip_id, trip_id, bus_type_id, sheet_no, count_date,
                        start_time, start_load, weather)
VALUES (9000, 22907888, 900, 9999, DATE '2026-12-12',
        INTERVAL '0 07:00:00' DAY TO SECOND, 5, 'dry');
INSERT INTO passenger_count (count_trip_id, stop_sequence, stop_id, boardings, alightings)
SELECT 9000, stop_sequence, stop_id,
       CASE stop_sequence WHEN 1 THEN 50 WHEN 2 THEN 30 ELSE 0 END,
       CASE stop_sequence WHEN 3 THEN 12 ELSE 0 END
FROM   trip_stop
WHERE  trip_id = 22907888 AND stop_sequence <= 3;

DECLARE
  v_pass  PLS_INTEGER := 0;
  v_fail  PLS_INTEGER := 0;

  PROCEDURE check_it (p_id VARCHAR2, p_type VARCHAR2, p_what VARCHAR2,
                      p_expected VARCHAR2, p_actual VARCHAR2) IS
    v_ok BOOLEAN := NVL(p_expected = p_actual, FALSE);
  BEGIN
    IF v_ok THEN v_pass := v_pass + 1; ELSE v_fail := v_fail + 1; END IF;
    DBMS_OUTPUT.PUT_LINE(RPAD(p_id, 5) || RPAD(p_type, 9) || RPAD(p_what, 44)
      || RPAD(p_expected, 11) || RPAD(NVL(p_actual, '(null)'), 11)
      || CASE WHEN v_ok THEN 'PASS' ELSE 'FAIL' END);
  END;

  -- runs a call that must fail and returns its error code, e.g. ORA-20001
  FUNCTION err_of (p_sql VARCHAR2) RETURN VARCHAR2 IS
    v_dummy VARCHAR2(4000);
  BEGIN
    EXECUTE IMMEDIATE 'SELECT TO_CHAR(' || p_sql || ') FROM dual' INTO v_dummy;
    RETURN 'no error';
  EXCEPTION
    WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('       message: ' || SQLERRM);
      RETURN 'ORA' || SQLCODE;
  END;
BEGIN
  DBMS_OUTPUT.PUT_LINE(RPAD('TEST', 5) || RPAD('TYPE', 9) || RPAD('WHAT', 44)
    || RPAD('EXPECTED', 11) || RPAD('ACTUAL', 11) || 'RESULT');

  -- fn_bus_capacity (lookup)
  check_it('F01', 'normal',  'fn_bus_capacity: 30 seated + 40 standing', '70',
           TO_CHAR(fn_bus_capacity(9000)));
  check_it('F02', 'invalid', 'fn_bus_capacity: counted trip 1 missing', 'ORA-20001',
           err_of('fn_bus_capacity(1)'));

  -- fn_stop_on_trip (validation)
  check_it('F03', 'normal',  'fn_stop_on_trip: stop 3 of 13', 'Y',
           fn_stop_on_trip(9000, 3));
  check_it('F04', 'edge',    'fn_stop_on_trip: last stop 13', 'Y',
           fn_stop_on_trip(9000, 13));
  check_it('F05', 'edge',    'fn_stop_on_trip: stop 14 (one past the end)', 'N',
           fn_stop_on_trip(9000, 14));
  check_it('F06', 'invalid', 'fn_stop_on_trip: counted trip 1 missing', 'ORA-20001',
           err_of('fn_stop_on_trip(1, 1)'));

  -- fn_bus_load (calculation)
  check_it('F07', 'edge',    'fn_bus_load: before stop 1 = start load', '5',
           TO_CHAR(fn_bus_load(9000, 0)));
  check_it('F08', 'normal',  'fn_bus_load: after stop 2 (5+50+30)', '85',
           TO_CHAR(fn_bus_load(9000, 2)));
  check_it('F09', 'normal',  'fn_bus_load: after stop 3 (85-12)', '73',
           TO_CHAR(fn_bus_load(9000, 3)));
  check_it('F10', 'invalid', 'fn_bus_load: counted trip 1 missing', 'ORA-20001',
           err_of('fn_bus_load(1, 1)'));

  -- fn_occupancy_pct (calculation)
  check_it('F11', 'normal',  'fn_occupancy_pct: 85 on a 70-place bus', '121.4',
           TO_CHAR(fn_occupancy_pct(85, 70)));
  check_it('F12', 'edge',    'fn_occupancy_pct: exactly full 70/70', '100',
           TO_CHAR(fn_occupancy_pct(70, 70)));
  check_it('F13', 'edge',    'fn_occupancy_pct: empty bus 0/70', '0',
           TO_CHAR(fn_occupancy_pct(0, 70)));
  check_it('F14', 'invalid', 'fn_occupancy_pct: capacity 0', 'ORA-20007',
           err_of('fn_occupancy_pct(10, 0)'));
  check_it('F15', 'invalid', 'fn_occupancy_pct: load -1', 'ORA-20003',
           err_of('fn_occupancy_pct(-1, 70)'));

  -- negative load: try to store 99 off at stop 3 when only 85 are on board.
  -- Since Phase VI the compound trigger refuses it before it can be saved
  -- (fn_bus_load keeps its own check as a second line of defence).
  DECLARE
    v_act VARCHAR2(20);
  BEGIN
    BEGIN
      UPDATE passenger_count SET alightings = 99
      WHERE  count_trip_id = 9000 AND stop_sequence = 3;
      v_act := 'no error';
    EXCEPTION
      WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('       message: ' || SQLERRM);
        v_act := 'ORA' || SQLCODE;
    END;
    check_it('F16', 'invalid', 'store 99 off when 85 on board (trigger)',
             'ORA-20003', v_act);
  END;

  DBMS_OUTPUT.PUT_LINE('TOTAL: ' || v_pass || ' PASS, ' || v_fail || ' FAIL');
END;
/

ROLLBACK;

BEGIN pkg_rule_clock.clear_test_date; END;
/

-- Proof that the test left nothing behind
SELECT (SELECT COUNT(*) FROM bus_type WHERE bus_type_id = 900)
     + (SELECT COUNT(*) FROM count_trip WHERE count_trip_id = 9000) AS test_rows_left
FROM dual;
