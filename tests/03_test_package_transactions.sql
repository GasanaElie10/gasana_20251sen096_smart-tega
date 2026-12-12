-- =============================================================================
-- Name     : NDAMUKUNDA Gasana Elie
-- Student  : 20251SEN096 | Group C
-- Project  : Smart-Tega: Bus Overcrowding and Peak-Demand Monitor
-- Phase V  | Test 03: pkg_smart_tega (bulk load, explicit cursor report)
--            and the TRANSACTION proof: a sheet that fails part-way leaves
--            the data unchanged.
-- How      : two test sheets are put in STG_SURVEY:
--              sheet 501 = good (route 101 towards town, 14 stops)
--              sheet 502 = bad: at stop 3, 20 get off when only 4 are on board
--            Each line prints  TEST | TYPE | WHAT | EXPECTED | ACTUAL | PASS/FAIL.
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

INSERT INTO stg_survey (sheet_no, survey_date, trip_start_time, route_id, direction_id,
                        bus_type, capacity_seated, capacity_standing, start_load,
                        weather, stop_sequence, boardings, alightings)
SELECT '501', '2026-12-14', '07:10', '101', '1', 'TEST coaster', '29', '10', '4', 'dry',
       TO_CHAR(stop_sequence),
       TO_CHAR(CASE WHEN stop_sequence <= 4 THEN 12 ELSE 1 END),
       TO_CHAR(CASE WHEN stop_sequence >  6 THEN 6  ELSE 0 END)
FROM   trip_stop WHERE trip_id = 24727494;

INSERT INTO stg_survey (sheet_no, survey_date, trip_start_time, route_id, direction_id,
                        bus_type, capacity_seated, capacity_standing, start_load,
                        weather, stop_sequence, boardings, alightings)
SELECT '502', '2026-12-14', '16:00', '101', '0', 'TEST coaster', '29', '10', '0', 'rain',
       TO_CHAR(stop_sequence), '2',
       CASE WHEN stop_sequence = 3 THEN '20' ELSE '0' END
FROM   trip_stop WHERE trip_id = 24729990;

DECLARE
  v_pass    PLS_INTEGER := 0;
  v_fail    PLS_INTEGER := 0;
  v_id      count_trip.count_trip_id%TYPE;
  v_rows    PLS_INTEGER;
  v_shown   PLS_INTEGER;
  v_act     VARCHAR2(100);
  v_before  VARCHAR2(100);
  v_after   VARCHAR2(100);

  PROCEDURE check_it (p_id VARCHAR2, p_type VARCHAR2, p_what VARCHAR2,
                      p_expected VARCHAR2, p_actual VARCHAR2) IS
    v_ok BOOLEAN := NVL(p_expected = p_actual, FALSE);
  BEGIN
    IF v_ok THEN v_pass := v_pass + 1; ELSE v_fail := v_fail + 1; END IF;
    DBMS_OUTPUT.PUT_LINE(RPAD(p_id, 5) || RPAD(p_type, 9) || RPAD(p_what, 46)
      || RPAD(p_expected, 22) || RPAD(NVL(p_actual, '(null)'), 22)
      || CASE WHEN v_ok THEN 'PASS' ELSE 'FAIL' END);
  END;

  FUNCTION err RETURN VARCHAR2 IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE('       message: ' || SQLERRM);
    RETURN 'ORA' || SQLCODE;
  END;

  -- what is in the survey tables right now
  FUNCTION snapshot RETURN VARCHAR2 IS
    v_t NUMBER; v_c NUMBER; v_b NUMBER;
  BEGIN
    SELECT COUNT(*) INTO v_t FROM count_trip;
    SELECT COUNT(*) INTO v_c FROM passenger_count;
    SELECT COUNT(*) INTO v_b FROM bus_type;
    RETURN 'trips ' || v_t || ', counts ' || v_c || ', bus ' || v_b;
  END;
BEGIN
  DBMS_OUTPUT.PUT_LINE(RPAD('TEST', 5) || RPAD('TYPE', 9) || RPAD('WHAT', 46)
    || RPAD('EXPECTED', 22) || RPAD('ACTUAL', 22) || 'RESULT');

  -- ===================== load_survey_sheet (BULK COLLECT + FORALL) =========
  pkg_smart_tega.load_survey_sheet(501, v_id, v_rows);
  check_it('K01', 'normal', 'load sheet 501: rows saved by FORALL', '14', TO_CHAR(v_rows));
  check_it('K02', 'normal', 'load sheet 501: OUT counted trip id', 'id given',
           CASE WHEN v_id IS NOT NULL THEN 'id given' END);
  check_it('K03', 'normal', 'load after stop 6 (4+12*4+1+1)', '54',
           TO_CHAR(fn_bus_load(v_id, 6)));

  -- ===================== TRANSACTION PROOF ==================================
  v_before := snapshot;
  BEGIN pkg_smart_tega.load_survey_sheet(502, v_id, v_rows);
        v_act := 'no error'; EXCEPTION WHEN OTHERS THEN v_act := err; END;
  v_after := snapshot;
  check_it('K04', 'invalid', 'sheet 502 fails at stop 3 (negative load)', 'ORA-20003', v_act);
  DBMS_OUTPUT.PUT_LINE('       before: ' || v_before);
  DBMS_OUTPUT.PUT_LINE('       after : ' || v_after);
  check_it('K05', 'rollback', 'tables unchanged after the failed sheet', 'unchanged',
           CASE WHEN v_before = v_after THEN 'unchanged' ELSE 'CHANGED' END);

  BEGIN pkg_smart_tega.load_survey_sheet(501, v_id, v_rows);
        v_act := 'no error'; EXCEPTION WHEN OTHERS THEN v_act := err; END;
  check_it('K06', 'invalid', 'sheet 501 loaded a second time', 'ORA-20008', v_act);

  BEGIN pkg_smart_tega.load_survey_sheet(777, v_id, v_rows);
        v_act := 'no error'; EXCEPTION WHEN OTHERS THEN v_act := err; END;
  check_it('K07', 'invalid', 'sheet 777 is not in staging', 'ORA-20006', v_act);

  -- ===================== peak_report (explicit cursor) =======================
  pkg_smart_tega.peak_report(DATE '2026-12-01', DATE '2026-12-31', 5, v_shown);
  check_it('K08', 'normal', 'peak report December: rows shown', '1', TO_CHAR(v_shown));

  pkg_smart_tega.peak_report(DATE '2026-12-14', DATE '2026-12-14', 1, v_shown);
  check_it('K09', 'edge', 'peak report one day, top 1', '1', TO_CHAR(v_shown));

  pkg_smart_tega.peak_report(DATE '2025-01-01', DATE '2025-01-31', 5, v_shown);
  check_it('K10', 'edge', 'peak report with no counts in the dates', '0', TO_CHAR(v_shown));

  BEGIN pkg_smart_tega.peak_report(DATE '2026-12-31', DATE '2026-12-01', 5, v_shown);
        v_act := 'no error'; EXCEPTION WHEN OTHERS THEN v_act := err; END;
  check_it('K11', 'invalid', 'peak report: dates the wrong way round', 'ORA-20009', v_act);

  BEGIN pkg_smart_tega.peak_report(DATE '2026-12-01', DATE '2026-12-31', 0, v_shown);
        v_act := 'no error'; EXCEPTION WHEN OTHERS THEN v_act := err; END;
  check_it('K12', 'invalid', 'peak report: top 0', 'ORA-20009', v_act);

  -- ===================== private helper is really hidden ====================
  BEGIN
    EXECUTE IMMEDIATE 'BEGIN DBMS_OUTPUT.PUT_LINE(pkg_smart_tega.fn_advice(120)); END;';
    v_act := 'callable';
  EXCEPTION WHEN OTHERS THEN v_act := err; END;
  check_it('K13', 'invalid', 'call private fn_advice from outside', 'ORA-6550', v_act);

  DBMS_OUTPUT.PUT_LINE('TOTAL: ' || v_pass || ' PASS, ' || v_fail || ' FAIL');
END;
/

ROLLBACK;

BEGIN pkg_rule_clock.clear_test_date; END;
/

SELECT (SELECT COUNT(*) FROM count_trip)
     + (SELECT COUNT(*) FROM passenger_count)
     + (SELECT COUNT(*) FROM stg_survey WHERE sheet_no IN ('501','502')) AS test_rows_left
FROM dual;
