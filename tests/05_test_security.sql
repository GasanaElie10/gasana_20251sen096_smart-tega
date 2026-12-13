-- =============================================================================
-- Name     : NDAMUKUNDA Gasana Elie
-- Student  : 20251SEN096 | Group C
-- Project  : Smart-Tega: Bus Overcrowding and Peak-Demand Monitor
-- Phase VI | Test 05: security
-- Shows    : PART 1 (as GASANA_ADMIN) - an SQL injection attempt fails
--            PART 2 (as SMARTTEGA_VIEWER) - a user without the privileges
--                                           is blocked
--            PART 3 (as SMARTTEGA_CLERK) - data entry only through my
--                                          procedures; cannot bypass the rule
-- Needs    : plsql/security/01 and 02 run first
-- Note     : this script CONNECTs as the two demo users. When it ends the
--            worksheet is connected as SMARTTEGA_CLERK: reconnect as
--            GASANA_ADMIN before running anything else.
-- No data is changed by this test.
-- =============================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED

SELECT USER AS username,
       SYS_CONTEXT('USERENV','CON_NAME') AS pdb_name
FROM   dual;

-- ======================= PART 1: SQL injection =============================
DECLARE
  v_pass  PLS_INTEGER := 0;
  v_fail  PLS_INTEGER := 0;
  v_n     PLS_INTEGER;
  v_act   VARCHAR2(100);
  v_bad   CONSTANT VARCHAR2(30) := 'x'' OR ''1''=''1';   -- x' OR '1'='1

  PROCEDURE check_it (p_id VARCHAR2, p_what VARCHAR2,
                      p_expected VARCHAR2, p_actual VARCHAR2) IS
    v_ok BOOLEAN := NVL(p_expected = p_actual, FALSE);
  BEGIN
    IF v_ok THEN v_pass := v_pass + 1; ELSE v_fail := v_fail + 1; END IF;
    DBMS_OUTPUT.PUT_LINE(RPAD(p_id, 5) || RPAD(p_what, 58)
      || RPAD(p_expected, 12) || RPAD(NVL(p_actual, '(null)'), 12)
      || CASE WHEN v_ok THEN 'PASS' ELSE 'FAIL' END);
  END;
BEGIN
  DBMS_OUTPUT.PUT_LINE('injection text used: ' || v_bad);
  DBMS_OUTPUT.PUT_LINE(RPAD('TEST', 5) || RPAD('WHAT', 58) || RPAD('EXPECTED', 12)
    || RPAD('ACTUAL', 12) || 'RESULT');

  -- S01 normal use
  prc_search_stops('sonatube', 'STOP_NAME', v_n);
  check_it('S01', 'normal search "sonatube" finds stops', 'found',
           CASE WHEN v_n > 0 THEN 'found' ELSE 'none' END);

  -- S02 what an UNSAFE version would do: text glued into the SQL
  --     (only built here to show the danger; not stored in the database)
  EXECUTE IMMEDIATE
    'SELECT COUNT(*) FROM stop WHERE stop_name = ''' || v_bad || ''''
    INTO v_n;
  DBMS_OUTPUT.PUT_LINE('       unsafe concatenation returned ' || v_n
    || ' rows = EVERY stop (the WHERE became always true)');
  DECLARE
    v_all PLS_INTEGER;
  BEGIN
    SELECT COUNT(*) INTO v_all FROM stop;
    check_it('S02', 'UNSAFE glued SQL: injection returns all stops', 'all rows',
             CASE WHEN v_n = v_all THEN 'all rows' ELSE TO_CHAR(v_n) END);
  END;

  -- S03 the same text through my procedure (bind variable)
  prc_search_stops(v_bad, 'STOP_NAME', v_n);
  check_it('S03', 'SAFE procedure: same injection text finds nothing', '0', TO_CHAR(v_n));

  -- S04 injection through the sort column
  BEGIN
    prc_search_stops('sonatube', 'stop_name; DROP TABLE stop', v_n);
    v_act := 'no error';
  EXCEPTION WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('       message: ' || SQLERRM);
    v_act := 'ORA' || SQLCODE;
  END;
  check_it('S04', 'sort column "stop_name; DROP TABLE stop" refused', 'ORA-20009', v_act);

  -- S05 over-long input
  BEGIN
    prc_search_stops(RPAD('a', 500, 'a'), 'STOP_NAME', v_n);
    v_act := 'no error';
  EXCEPTION WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('       message: ' || SQLERRM);
    v_act := 'ORA' || SQLCODE;
  END;
  check_it('S05', 'search text of 500 characters refused', 'ORA-20009', v_act);

  SELECT COUNT(*) INTO v_n FROM user_tables WHERE table_name = 'STOP';
  check_it('S06', 'table STOP still exists after the attempts', '1', TO_CHAR(v_n));

  DBMS_OUTPUT.PUT_LINE('PART 1 TOTAL: ' || v_pass || ' PASS, ' || v_fail || ' FAIL');
END;
/

-- ======================= PART 2: user WITHOUT the privileges ===============
-- Passwords are typed when the test runs (never stored in this file).
SET VERIFY OFF
ACCEPT viewer_pwd CHAR PROMPT 'Password for SMARTTEGA_VIEWER: ' HIDE
ACCEPT clerk_pwd  CHAR PROMPT 'Password for SMARTTEGA_CLERK: ' HIDE
CONNECT smarttega_viewer/"&viewer_pwd"@localhost:1521/c_20251sen096_gasana_stega_db
SET SERVEROUTPUT ON SIZE UNLIMITED
SELECT USER AS username, SYS_CONTEXT('USERENV','CON_NAME') AS pdb_name FROM dual;

DECLARE
  v_pass PLS_INTEGER := 0;
  v_fail PLS_INTEGER := 0;
  v_n    NUMBER;
  v_act  VARCHAR2(100);

  PROCEDURE check_it (p_id VARCHAR2, p_what VARCHAR2,
                      p_expected VARCHAR2, p_actual VARCHAR2) IS
    v_ok BOOLEAN := NVL(p_expected = p_actual, FALSE);
  BEGIN
    IF v_ok THEN v_pass := v_pass + 1; ELSE v_fail := v_fail + 1; END IF;
    DBMS_OUTPUT.PUT_LINE(RPAD(p_id, 5) || RPAD(p_what, 58)
      || RPAD(p_expected, 12) || RPAD(NVL(p_actual, '(null)'), 12)
      || CASE WHEN v_ok THEN 'PASS' ELSE 'FAIL' END);
  END;

  FUNCTION try (p_sql VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    EXECUTE IMMEDIATE p_sql;
    RETURN 'OK';
  EXCEPTION WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('       message: ' || REPLACE(SQLERRM, CHR(10), ' '));
    RETURN 'ORA' || SQLCODE;
  END;
BEGIN
  DBMS_OUTPUT.PUT_LINE(RPAD('TEST', 5) || RPAD('WHAT', 58) || RPAD('EXPECTED', 12)
    || RPAD('ACTUAL', 12) || 'RESULT');

  EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM gasana_admin.vw_route_stops' INTO v_n;
  check_it('V01', 'viewer CAN read the report view', 'allowed',
           CASE WHEN v_n > 0 THEN 'allowed' END);

  check_it('V02', 'viewer INSERT into BUS_TYPE', 'ORA-942',
    try('INSERT INTO gasana_admin.bus_type (type_name, seated_capacity, standing_capacity)
         VALUES (''HACK'', 1, 1)'));
  check_it('V03', 'viewer DELETE from PASSENGER_COUNT', 'ORA-942',
    try('DELETE FROM gasana_admin.passenger_count'));
  check_it('V04', 'viewer reads AUDIT_LOG', 'ORA-942',
    try('SELECT COUNT(*) FROM gasana_admin.audit_log'));
  check_it('V05', 'viewer runs prc_record_count', 'ORA-6550',
    try('DECLARE l NUMBER; p NUMBER; BEGIN
           gasana_admin.prc_record_count(1, 1, 1, 0, p_load => l, p_occupancy_pct => p);
         END;'));

  DBMS_OUTPUT.PUT_LINE('PART 2 TOTAL: ' || v_pass || ' PASS, ' || v_fail || ' FAIL');
END;
/

-- ======================= PART 3: clerk (data entry) =========================
CONNECT smarttega_clerk/"&clerk_pwd"@localhost:1521/c_20251sen096_gasana_stega_db
SET SERVEROUTPUT ON SIZE UNLIMITED
SELECT USER AS username, SYS_CONTEXT('USERENV','CON_NAME') AS pdb_name FROM dual;

DECLARE
  v_pass PLS_INTEGER := 0;
  v_fail PLS_INTEGER := 0;

  PROCEDURE check_it (p_id VARCHAR2, p_what VARCHAR2,
                      p_expected VARCHAR2, p_actual VARCHAR2) IS
    v_ok BOOLEAN := NVL(p_expected = p_actual, FALSE);
  BEGIN
    IF v_ok THEN v_pass := v_pass + 1; ELSE v_fail := v_fail + 1; END IF;
    DBMS_OUTPUT.PUT_LINE(RPAD(p_id, 5) || RPAD(p_what, 58)
      || RPAD(p_expected, 12) || RPAD(NVL(p_actual, '(null)'), 12)
      || CASE WHEN v_ok THEN 'PASS' ELSE 'FAIL' END);
  END;

  FUNCTION try (p_sql VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    EXECUTE IMMEDIATE p_sql;
    RETURN 'OK';
  EXCEPTION WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('       message: ' || REPLACE(SQLERRM, CHR(10), ' '));
    RETURN 'ORA' || SQLCODE;
  END;
BEGIN
  DBMS_OUTPUT.PUT_LINE(RPAD('TEST', 5) || RPAD('WHAT', 58) || RPAD('EXPECTED', 12)
    || RPAD('ACTUAL', 12) || 'RESULT');

  check_it('C01', 'clerk INSERT straight into PASSENGER_COUNT', 'ORA-942',
    try('INSERT INTO gasana_admin.passenger_count (count_trip_id, stop_sequence, stop_id)
         VALUES (1, 1, 1)'));
  -- the clerk may run the procedure: it answers with MY error (-20001), which
  -- proves the call was allowed and the procedure's own checks ran
  check_it('C02', 'clerk runs prc_record_count (trip 1 does not exist)', 'ORA-20001',
    try('DECLARE l NUMBER; p NUMBER; BEGIN
           gasana_admin.prc_record_count(1, 1, 1, 0, p_load => l, p_occupancy_pct => p);
         END;'));
  check_it('C03', 'clerk tries to set a test date to bypass the rule', 'ORA-6550',
    try('BEGIN gasana_admin.pkg_rule_clock.set_test_date(SYSDATE); END;'));
  check_it('C04', 'clerk tries to write an audit row directly', 'ORA-6550',
    try('BEGIN gasana_admin.pkg_audit.log_attempt(''X'', ''DELETE'', ''ALLOWED''); END;'));

  DBMS_OUTPUT.PUT_LINE('PART 3 TOTAL: ' || v_pass || ' PASS, ' || v_fail || ' FAIL');
END;
/

PROMPT Test finished. This worksheet is now connected as SMARTTEGA_CLERK:
PROMPT reconnect as GASANA_ADMIN before running other scripts.
