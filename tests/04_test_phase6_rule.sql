-- =============================================================================
-- Name     : NDAMUKUNDA Gasana Elie
-- Student  : 20251SEN096 | Group C
-- Project  : Smart-Tega: Bus Overcrowding and Peak-Demand Monitor
-- Phase VI | Test 04: the weekday / holiday rule, triggers and audit log
-- Shows    : - INSERT, UPDATE and DELETE on a weekday are denied
--            - INSERT on a weekend is allowed
--            - INSERT on a holiday is denied
--            - the compound trigger creates overload alerts by itself
--            - every attempt, allowed or denied, is in AUDIT_LOG with the user
--            - the message for a denied action is clear
-- How      : the rule's "today" is set with pkg_rule_clock.set_test_date, so
--            weekday, weekend and holiday can be shown on any real day
--            (report question 7). The data changes are undone with ROLLBACK;
--            the audit rows stay on purpose: they are the evidence, and each
--            one is marked [TEST DATE ...].
-- Run as   : GASANA_ADMIN in c_20251sen096_gasana_stega_db
-- =============================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET VERIFY OFF

SELECT USER AS username,
       SYS_CONTEXT('USERENV','CON_NAME') AS pdb_name,
       TO_CHAR(SYSDATE,'YYYY-MM-DD HH24:MI:SS DY') AS real_time
FROM   dual;

-- remember where the audit log is now, to show only this run's rows
COLUMN first_audit_id NEW_VALUE v_first NOPRINT
SELECT NVL(MAX(audit_id), 0) + 1 AS first_audit_id FROM audit_log;

DECLARE
  v_pass  PLS_INTEGER := 0;
  v_fail  PLS_INTEGER := 0;
  v_act   VARCHAR2(100);
  v_n     NUMBER;

  PROCEDURE check_it (p_id VARCHAR2, p_type VARCHAR2, p_what VARCHAR2,
                      p_expected VARCHAR2, p_actual VARCHAR2) IS
    v_ok BOOLEAN := NVL(p_expected = p_actual, FALSE);
  BEGIN
    IF v_ok THEN v_pass := v_pass + 1; ELSE v_fail := v_fail + 1; END IF;
    DBMS_OUTPUT.PUT_LINE(RPAD(p_id, 5) || RPAD(p_type, 9) || RPAD(p_what, 50)
      || RPAD(p_expected, 11) || RPAD(NVL(p_actual, '(null)'), 11)
      || CASE WHEN v_ok THEN 'PASS' ELSE 'FAIL' END);
  END;

  -- runs one statement and returns 'OK' or its error code
  FUNCTION try (p_sql VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    EXECUTE IMMEDIATE p_sql;
    RETURN 'OK';
  EXCEPTION
    WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('       message: ' || SQLERRM);
      RETURN 'ORA' || SQLCODE;
  END;
BEGIN
  DBMS_OUTPUT.PUT_LINE(RPAD('TEST', 5) || RPAD('TYPE', 9) || RPAD('WHAT', 50)
    || RPAD('EXPECTED', 11) || RPAD('ACTUAL', 11) || 'RESULT');

  -- ========== WEEKDAY: Monday 14 Dec 2026 ==========
  pkg_rule_clock.set_test_date(DATE '2026-12-14');
  check_it('R01', 'weekday', 'INSERT into BUS_TYPE on Monday', 'ORA-20010',
    try('INSERT INTO bus_type (type_name, seated_capacity, standing_capacity)
         VALUES (''TEST weekday'', 30, 10)'));
  check_it('R02', 'weekday', 'UPDATE COUNT_TRIP on Monday', 'ORA-20010',
    try('UPDATE count_trip SET weather = ''dry'''));
  check_it('R03', 'weekday', 'DELETE from PASSENGER_COUNT on Monday', 'ORA-20010',
    try('DELETE FROM passenger_count'));

  -- ========== PUBLIC HOLIDAY: New Year's Day (a Friday) and 2 Jan (a Saturday)
  pkg_rule_clock.set_test_date(DATE '2027-01-01');
  check_it('R04', 'holiday', 'INSERT into HOLIDAYS on New Year''s Day', 'ORA-20010',
    try('INSERT INTO holidays (holiday_date, holiday_name)
         VALUES (DATE ''2027-03-10'', ''TEST'')'));
  pkg_rule_clock.set_test_date(DATE '2027-01-02');
  check_it('R05', 'holiday', 'INSERT into BUS_TYPE on Sat 2 Jan (holiday)', 'ORA-20010',
    try('INSERT INTO bus_type (type_name, seated_capacity, standing_capacity)
         VALUES (''TEST holiday'', 30, 10)'));

  -- ========== WEEKEND: Saturday 19 Dec 2026 ==========
  pkg_rule_clock.set_test_date(DATE '2026-12-19');
  check_it('R06', 'weekend', 'INSERT into BUS_TYPE on Saturday', 'OK',
    try('INSERT INTO bus_type (bus_type_id, type_name, seated_capacity, standing_capacity)
         VALUES (901, ''TEST coaster'', 20, 10)'));
  check_it('R07', 'weekend', 'INSERT into COUNT_TRIP on Saturday', 'OK',
    try('INSERT INTO count_trip (count_trip_id, trip_id, bus_type_id, sheet_no,
           count_date, start_time, start_load, weather)
         VALUES (9100, 22907888, 901, 9100, DATE ''2026-12-19'',
                 INTERVAL ''0 07:00:00'' DAY TO SECOND, 5, ''dry'')'));
  -- 13 stops: 10 on at stops 1-3, 4 off from stop 6 -> loads 15,25,35,35,35,31,...
  check_it('R08', 'weekend', 'INSERT 13 counts (compound trigger) on Saturday', 'OK',
    try('INSERT INTO passenger_count (count_trip_id, stop_sequence, stop_id,
                                      boardings, alightings)
         SELECT 9100, stop_sequence, stop_id,
                CASE WHEN stop_sequence <= 3 THEN 10 ELSE 0 END,
                CASE WHEN stop_sequence >  5 THEN 4  ELSE 0 END
         FROM trip_stop WHERE trip_id = 22907888'));

  SELECT COUNT(*) INTO v_n FROM overload_alert WHERE count_trip_id = 9100;
  check_it('R09', 'trigger', 'alerts made by the trigger (load > 30)', '4', TO_CHAR(v_n));

  check_it('R10', 'trigger', 'UPDATE to a negative load is refused', 'ORA-20003',
    try('UPDATE passenger_count SET alightings = 90
         WHERE count_trip_id = 9100 AND stop_sequence = 6'));

  pkg_rule_clock.clear_test_date;

  -- ========== AUDIT LOG ==========
  SELECT COUNT(*) INTO v_n FROM audit_log WHERE audit_id >= &v_first AND status = 'DENIED';
  check_it('R11', 'audit', 'DENIED attempts logged (R01-R05)', '5', TO_CHAR(v_n));

  SELECT COUNT(*) INTO v_n FROM audit_log WHERE audit_id >= &v_first AND status = 'ALLOWED';
  check_it('R12', 'audit', 'ALLOWED attempts logged (R06-R08, alert, R10)', '5', TO_CHAR(v_n));

  SELECT COUNT(*) INTO v_n FROM audit_log
  WHERE  audit_id >= &v_first AND username = SYS_CONTEXT('USERENV', 'SESSION_USER');
  check_it('R13', 'audit', 'every row has the user''s name', '10', TO_CHAR(v_n));

  DBMS_OUTPUT.PUT_LINE('TOTAL: ' || v_pass || ' PASS, ' || v_fail || ' FAIL');
END;
/

ROLLBACK;

BEGIN pkg_rule_clock.clear_test_date; END;
/

-- The audit rows of this run: they stayed after the ROLLBACK
COLUMN table_name FORMAT A16
COLUMN username   FORMAT A14
COLUMN details    FORMAT A90
SELECT audit_id, TO_CHAR(action_time, 'YYYY-MM-DD HH24:MI:SS') AS real_time,
       username, table_name, action, status, details
FROM   audit_log
WHERE  audit_id >= &v_first
ORDER  BY audit_id;

-- The data changes did not stay
SELECT (SELECT COUNT(*) FROM bus_type WHERE bus_type_id = 901)
     + (SELECT COUNT(*) FROM count_trip WHERE count_trip_id = 9100)
     + (SELECT COUNT(*) FROM overload_alert WHERE count_trip_id = 9100) AS test_rows_left
FROM dual;
