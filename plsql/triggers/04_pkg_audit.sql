-- =============================================================================
-- Name     : NDAMUKUNDA Gasana Elie
-- Student  : 20251SEN096 | Group C
-- Project  : Smart-Tega: Bus Overcrowding and Peak-Demand Monitor
-- Phase VI | Script 04: pkg_audit (Task 3 helper + Task 4 logging)
-- Purpose  : Every trigger calls pkg_audit.check_rule. It
--              1. asks fn_restriction_reason whether today is forbidden,
--              2. writes ONE row in AUDIT_LOG: ALLOWED or DENIED,
--              3. if forbidden, stops the change with a clear message.
-- Report question 3 (denied attempts are still saved):
--            log_attempt runs as an AUTONOMOUS TRANSACTION. It commits its
--            own audit row in a separate transaction, so when the trigger
--            then raises the error and Oracle cancels the user's change,
--            the DENIED row is NOT cancelled with it.
-- Protected: BUS_TYPE, COUNT_TRIP, PASSENGER_COUNT, OVERLOAD_ALERT, HOLIDAYS
--            (the data that changes). The GTFS timetable tables are read-only
--            for everybody except the owner (see the security script).
-- Run as   : GASANA_ADMIN in c_20251sen096_gasana_stega_db
-- =============================================================================
CREATE OR REPLACE PACKAGE pkg_audit AS

  -- my error number for a forbidden day (next free number after Phase V)
  c_err_forbidden_day CONSTANT PLS_INTEGER := -20010;
  e_forbidden_day     EXCEPTION;
  PRAGMA EXCEPTION_INIT(e_forbidden_day, -20010);

  -- writes one audit row and commits it on its own (autonomous transaction)
  PROCEDURE log_attempt (
    p_table_name  IN audit_log.table_name%TYPE,
    p_action      IN audit_log.action%TYPE,
    p_status      IN audit_log.status%TYPE,
    p_details     IN audit_log.details%TYPE DEFAULT NULL
  );

  -- called by every trigger: logs the attempt, raises -20010 if forbidden
  PROCEDURE check_rule (
    p_table_name  IN audit_log.table_name%TYPE,
    p_action      IN audit_log.action%TYPE
  );

END pkg_audit;
/
SHOW ERRORS PACKAGE pkg_audit

CREATE OR REPLACE PACKAGE BODY pkg_audit AS

  PROCEDURE log_attempt (
    p_table_name  IN audit_log.table_name%TYPE,
    p_action      IN audit_log.action%TYPE,
    p_status      IN audit_log.status%TYPE,
    p_details     IN audit_log.details%TYPE DEFAULT NULL
  ) IS
    PRAGMA AUTONOMOUS_TRANSACTION;   -- this insert has its own transaction
    v_details audit_log.details%TYPE := p_details;
  BEGIN
    -- a test date is always visible in the log
    IF pkg_rule_clock.fn_test_mode = 'Y' THEN
      v_details := SUBSTR(v_details || ' [TEST DATE '
                   || TO_CHAR(pkg_rule_clock.fn_today, 'YYYY-MM-DD') || ']', 1, 4000);
    END IF;

    INSERT INTO audit_log (table_name, action, username, action_time, status, details)
    VALUES (p_table_name, p_action,
            SYS_CONTEXT('USERENV', 'SESSION_USER'),   -- who really did it
            SYSTIMESTAMP,                              -- the real time
            p_status, v_details);
    COMMIT;   -- commits ONLY the audit row, not the user's change
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;
      RAISE_APPLICATION_ERROR(pkg_smart_tega.c_err_unexpected,
        'pkg_audit.log_attempt: ' || SQLERRM);
  END log_attempt;

  PROCEDURE check_rule (
    p_table_name  IN audit_log.table_name%TYPE,
    p_action      IN audit_log.action%TYPE
  ) IS
    v_reason VARCHAR2(200) := fn_restriction_reason;   -- NULL = allowed
  BEGIN
    IF v_reason IS NULL THEN
      log_attempt(p_table_name, p_action, 'ALLOWED', 'weekend, not a holiday');
    ELSE
      log_attempt(p_table_name, p_action, 'DENIED', 'today is a ' || v_reason);
      RAISE_APPLICATION_ERROR(c_err_forbidden_day,
        p_action || ' on ' || p_table_name || ' is not allowed today: '
        || v_reason || '. Changes are only allowed on weekends that are '
        || 'not public holidays.');
    END IF;
  END check_rule;

END pkg_audit;
/
SHOW ERRORS PACKAGE BODY pkg_audit
