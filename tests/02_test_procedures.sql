-- =============================================================================
-- Name     : NDAMUKUNDA Gasana Elie
-- Student  : 20251SEN096 | Group C
-- Project  : Smart-Tega: Bus Overcrowding and Peak-Demand Monitor
-- Phase V  | Test 02: prc_start_count_trip and prc_record_count
--            (normal, edge and invalid inputs; OUT and IN OUT parameters)
-- How      : each line prints  TEST | TYPE | WHAT | EXPECTED | ACTUAL | PASS/FAIL.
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

-- Test bus: 30 seated + 40 standing = 70 places
INSERT INTO bus_type (bus_type_id, type_name, seated_capacity, standing_capacity)
VALUES (900, 'TEST big', 30, 40);

DECLARE
  v_pass  PLS_INTEGER := 0;
  v_fail  PLS_INTEGER := 0;
  v_id    count_trip.count_trip_id%TYPE;
  v_id2   count_trip.count_trip_id%TYPE;
  v_load  NUMBER;
  v_pct   NUMBER;
  v_act   VARCHAR2(100);
  c_start CONSTANT INTERVAL DAY(0) TO SECOND(0) := INTERVAL '0 07:00:00' DAY TO SECOND;

  PROCEDURE check_it (p_id VARCHAR2, p_type VARCHAR2, p_what VARCHAR2,
                      p_expected VARCHAR2, p_actual VARCHAR2) IS
    v_ok BOOLEAN := NVL(p_expected = p_actual, FALSE);
  BEGIN
    IF v_ok THEN v_pass := v_pass + 1; ELSE v_fail := v_fail + 1; END IF;
    DBMS_OUTPUT.PUT_LINE(RPAD(p_id, 5) || RPAD(p_type, 9) || RPAD(p_what, 46)
      || RPAD(p_expected, 13) || RPAD(NVL(p_actual, '(null)'), 13)
      || CASE WHEN v_ok THEN 'PASS' ELSE 'FAIL' END);
  END;

  FUNCTION err RETURN VARCHAR2 IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE('       message: ' || SQLERRM);
    RETURN 'ORA' || SQLCODE;
  END;
BEGIN
  DBMS_OUTPUT.PUT_LINE(RPAD('TEST', 5) || RPAD('TYPE', 9) || RPAD('WHAT', 46)
    || RPAD('EXPECTED', 13) || RPAD('ACTUAL', 13) || 'RESULT');

  -- ===================== prc_start_count_trip =====================
  prc_start_count_trip(22907888, 'TEST big', 9998, DATE '2026-12-12', c_start, 5, 'dry', v_id);
  check_it('P01', 'normal', 'start trip: OUT gives a new id', 'id given',
           CASE WHEN v_id IS NOT NULL THEN 'id given' END);

  prc_start_count_trip(22907888, 'TEST big', 9997, DATE '2026-12-12', c_start, 0, 'rain', v_id2);
  check_it('P02', 'edge', 'start trip with 0 people on board', 'id given',
           CASE WHEN v_id2 IS NOT NULL THEN 'id given' END);

  BEGIN prc_start_count_trip(22907888, 'TEST big', 9998, DATE '2026-12-12', c_start, 5, 'dry', v_id2);
        v_act := 'no error'; EXCEPTION WHEN OTHERS THEN v_act := err; END;
  check_it('P03', 'invalid', 'start trip: same sheet 9998 again', 'ORA-20008', v_act);

  BEGIN prc_start_count_trip(22907888, 'no such bus', 9996, DATE '2026-12-12', c_start, 5, 'dry', v_id2);
        v_act := 'no error'; EXCEPTION WHEN OTHERS THEN v_act := err; END;
  check_it('P04', 'invalid', 'start trip: unknown bus type', 'ORA-20005', v_act);

  BEGIN prc_start_count_trip(1, 'TEST big', 9996, DATE '2026-12-12', c_start, 5, 'dry', v_id2);
        v_act := 'no error'; EXCEPTION WHEN OTHERS THEN v_act := err; END;
  check_it('P05', 'invalid', 'start trip: GTFS trip 1 does not exist', 'ORA-20009', v_act);

  BEGIN prc_start_count_trip(22907888, 'TEST big', 9996, DATE '2026-12-12', c_start, -2, 'dry', v_id2);
        v_act := 'no error'; EXCEPTION WHEN OTHERS THEN v_act := err; END;
  check_it('P06', 'invalid', 'start trip: -2 people on board', 'ORA-20004', v_act);

  -- ===================== prc_record_count =====================
  v_load := 5;   -- IN OUT: load before stop 1
  prc_record_count(v_id, 1, 50, 0, p_load => v_load, p_occupancy_pct => v_pct);
  check_it('P07', 'normal', 'stop 1: 5 + 50 on -> load / %', '55 / 78.6',
           v_load || ' / ' || v_pct);

  prc_record_count(v_id, 2, 30, 0, p_load => v_load, p_occupancy_pct => v_pct);
  check_it('P08', 'normal', 'stop 2: IN OUT load reused, 30 on', '85 / 121.4',
           v_load || ' / ' || v_pct);

  v_load := NULL;  -- NULL = let the procedure calculate the load before stop 3
  prc_record_count(v_id, 3, 0, 12, p_load => v_load, p_occupancy_pct => v_pct);
  check_it('P09', 'normal', 'stop 3: load calculated, 12 off', '73 / 104.3',
           v_load || ' / ' || v_pct);

  prc_record_count(v_id, 4, 0, 0, p_load => v_load, p_occupancy_pct => v_pct);
  check_it('P10', 'edge', 'stop 4: nobody on or off', '73 / 104.3',
           v_load || ' / ' || v_pct);

  v_load := NULL;
  prc_record_count(v_id, 13, 0, 73, p_load => v_load, p_occupancy_pct => v_pct);
  check_it('P11', 'edge', 'last stop 13: everybody gets off', '0 / 0',
           v_load || ' / ' || v_pct);

  BEGIN v_load := NULL; prc_record_count(v_id, 14, 1, 0, p_load => v_load, p_occupancy_pct => v_pct);
        v_act := 'no error'; EXCEPTION WHEN OTHERS THEN v_act := err; END;
  check_it('P12', 'invalid', 'stop 14 is not on this 13-stop trip', 'ORA-20002', v_act);

  BEGIN v_load := NULL; prc_record_count(v_id, 5, 0, 99, p_load => v_load, p_occupancy_pct => v_pct);
        v_act := 'no error'; EXCEPTION WHEN OTHERS THEN v_act := err; END;
  check_it('P13', 'invalid', 'stop 5: 99 off when 73 on board', 'ORA-20003', v_act);

  BEGIN v_load := NULL; prc_record_count(v_id, 3, 1, 0, p_load => v_load, p_occupancy_pct => v_pct);
        v_act := 'no error'; EXCEPTION WHEN OTHERS THEN v_act := err; END;
  check_it('P14', 'invalid', 'stop 3 counted twice', 'ORA-20008', v_act);

  BEGIN v_load := NULL; prc_record_count(v_id, 5, -1, 0, p_load => v_load, p_occupancy_pct => v_pct);
        v_act := 'no error'; EXCEPTION WHEN OTHERS THEN v_act := err; END;
  check_it('P15', 'invalid', 'stop 5: -1 people got on', 'ORA-20004', v_act);

  BEGIN v_load := NULL; prc_record_count(1, 1, 1, 0, p_load => v_load, p_occupancy_pct => v_pct);
        v_act := 'no error'; EXCEPTION WHEN OTHERS THEN v_act := err; END;
  check_it('P16', 'invalid', 'counted trip 1 does not exist', 'ORA-20001', v_act);

  DBMS_OUTPUT.PUT_LINE('TOTAL: ' || v_pass || ' PASS, ' || v_fail || ' FAIL');
END;
/

ROLLBACK;

BEGIN pkg_rule_clock.clear_test_date; END;
/

SELECT (SELECT COUNT(*) FROM bus_type WHERE bus_type_id = 900)
     + (SELECT COUNT(*) FROM count_trip WHERE sheet_no IN (9997, 9998)) AS test_rows_left
FROM dual;
