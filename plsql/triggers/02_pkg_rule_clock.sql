-- =============================================================================
-- Name     : NDAMUKUNDA Gasana Elie
-- Student  : 20251SEN096 | Group C
-- Project  : Smart-Tega: Bus Overcrowding and Peak-Demand Monitor
-- Phase VI | Script 02: pkg_rule_clock (the "today" the rule uses)
-- Purpose  : The weekday/holiday rule depends on today's date. To show the
--            weekend and holiday tests on any day (report question 7), the
--            rule asks this package for "today" instead of calling SYSDATE.
--              - normally            : today = SYSDATE
--              - during a test       : today = the date set with set_test_date
--            The test date lives in package memory, so it only affects the
--            session that set it, and disappears when that session ends.
-- Safety   : only the owner (GASANA_ADMIN) can run this package: no role or
--            other user gets EXECUTE on it. Every audit row also records the
--            real time (SYSTIMESTAMP) and says when a test date was used, so a
--            test date can never hide what really happened.
-- Run as   : GASANA_ADMIN in c_20251sen096_gasana_stega_db
-- =============================================================================
CREATE OR REPLACE PACKAGE pkg_rule_clock AS

  -- the date the rule should treat as "today"
  FUNCTION fn_today RETURN DATE;

  -- Y when a test date is active in this session
  FUNCTION fn_test_mode RETURN VARCHAR2;

  -- tests only: pretend that today is p_date (time part removed)
  PROCEDURE set_test_date (p_date IN DATE);

  -- back to the real date
  PROCEDURE clear_test_date;

END pkg_rule_clock;
/
SHOW ERRORS PACKAGE pkg_rule_clock

CREATE OR REPLACE PACKAGE BODY pkg_rule_clock AS

  g_test_date DATE;   -- private: NULL = use the real date

  FUNCTION fn_today RETURN DATE IS
  BEGIN
    RETURN NVL(g_test_date, TRUNC(SYSDATE));
  END fn_today;

  FUNCTION fn_test_mode RETURN VARCHAR2 IS
  BEGIN
    RETURN CASE WHEN g_test_date IS NULL THEN 'N' ELSE 'Y' END;
  END fn_test_mode;

  PROCEDURE set_test_date (p_date IN DATE) IS
  BEGIN
    IF p_date IS NULL THEN
      RAISE_APPLICATION_ERROR(pkg_smart_tega.c_err_bad_parameter,
        'Test date must not be empty. Use clear_test_date to go back to today.');
    END IF;
    g_test_date := TRUNC(p_date);
  END set_test_date;

  PROCEDURE clear_test_date IS
  BEGIN
    g_test_date := NULL;
  END clear_test_date;

END pkg_rule_clock;
/
SHOW ERRORS PACKAGE BODY pkg_rule_clock
