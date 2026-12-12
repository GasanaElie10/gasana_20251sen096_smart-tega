-- =============================================================================
-- Name     : NDAMUKUNDA Gasana Elie
-- Student  : 20251SEN096 | Group C
-- Project  : Smart-Tega: Bus Overcrowding and Peak-Demand Monitor
-- Phase VI | Script 03: the weekday / holiday check (Task 2)
-- Objects  : fn_restriction_reason  returns WHY a day is forbidden, or NULL
--            fn_is_restricted_day   returns 'Y' (forbidden) or 'N' (allowed)
-- Rule     : INSERT, UPDATE and DELETE are forbidden
--              - Monday to Friday, and
--              - on a public holiday of the upcoming month (HOLIDAYS table).
-- Upcoming month (report question 1):
--            the holidays that count are those from the first day of the
--            current month to the last day of the next month:
--               TRUNC(today,'MM')  ..  LAST_DAY(ADD_MONTHS(today, 1))
--            ADD_MONTHS moves 2026-12 to 2027-01 (the year changes by itself)
--            and LAST_DAY gives 28, 29, 30 or 31 correctly, so the end of a
--            month or a year needs no special code.
-- Weekday  : the day name is read with NLS_DATE_LANGUAGE=ENGLISH, so the
--            check works whatever language the session uses.
-- Run as   : GASANA_ADMIN in c_20251sen096_gasana_stega_db
-- =============================================================================
CREATE OR REPLACE FUNCTION fn_restriction_reason (
  p_date IN DATE DEFAULT NULL       -- NULL = "today" from pkg_rule_clock
) RETURN VARCHAR2
IS
  v_day       DATE := TRUNC(NVL(p_date, pkg_rule_clock.fn_today));
  v_today     DATE := pkg_rule_clock.fn_today;
  v_day_name  VARCHAR2(3);
  v_holiday   holidays.holiday_name%TYPE;
BEGIN
  -- 1. public holiday of the current or upcoming month?
  BEGIN
    SELECT holiday_name
    INTO   v_holiday
    FROM   holidays
    WHERE  holiday_date = v_day
    AND    holiday_date BETWEEN TRUNC(v_today, 'MM')
                            AND LAST_DAY(ADD_MONTHS(v_today, 1));
    RETURN 'public holiday (' || v_holiday || ', '
           || TO_CHAR(v_day, 'DD Mon YYYY', 'NLS_DATE_LANGUAGE=ENGLISH') || ')';
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      NULL;  -- not a holiday: check the weekday
  END;

  -- 2. weekday?
  v_day_name := TO_CHAR(v_day, 'DY', 'NLS_DATE_LANGUAGE=ENGLISH');
  IF v_day_name NOT IN ('SAT', 'SUN') THEN
    RETURN 'weekday (' || TO_CHAR(v_day, 'fmDay DD Mon YYYY',
                                  'NLS_DATE_LANGUAGE=ENGLISH') || ')';
  END IF;

  RETURN NULL;  -- weekend and not a holiday: allowed

EXCEPTION
  WHEN OTHERS THEN
    RAISE_APPLICATION_ERROR(pkg_smart_tega.c_err_unexpected,
      'fn_restriction_reason: ' || SQLERRM);
END fn_restriction_reason;
/
SHOW ERRORS FUNCTION fn_restriction_reason

CREATE OR REPLACE FUNCTION fn_is_restricted_day (
  p_date IN DATE DEFAULT NULL
) RETURN VARCHAR2
IS
BEGIN
  RETURN CASE WHEN fn_restriction_reason(p_date) IS NULL THEN 'N' ELSE 'Y' END;
END fn_is_restricted_day;
/
SHOW ERRORS FUNCTION fn_is_restricted_day

-- Proof: the check on a few real dates (today is the real date here)
COLUMN checked_date FORMAT A16
COLUMN restricted   FORMAT A10
COLUMN reason       FORMAT A50
SELECT TO_CHAR(d, 'YYYY-MM-DD DY', 'NLS_DATE_LANGUAGE=ENGLISH') AS checked_date,
       fn_is_restricted_day(d)                                  AS restricted,
       NVL(fn_restriction_reason(d), 'allowed (weekend)')       AS reason
FROM  (SELECT TRUNC(SYSDATE)    AS d FROM dual UNION ALL
       SELECT DATE '2026-12-14'      FROM dual UNION ALL
       SELECT DATE '2026-12-26'      FROM dual UNION ALL
       SELECT DATE '2027-01-01'      FROM dual UNION ALL
       SELECT DATE '2027-01-02'      FROM dual UNION ALL
       SELECT DATE '2027-01-09'      FROM dual)
ORDER BY d;

-- Proof of the month and year change (report question 1):
-- seen from 31 Dec 2026, 1 Feb 2027 is NOT yet in the window, so it is only
-- refused as a weekday; seen from 15 Jan 2027 it is a holiday of the upcoming
-- month. The test date is cleared at the end.
BEGIN pkg_rule_clock.set_test_date(DATE '2026-12-31'); END;
/
SELECT '31 Dec 2026' AS seen_from, fn_restriction_reason(DATE '2027-02-01') AS reason_for_1_feb FROM dual;
BEGIN pkg_rule_clock.set_test_date(DATE '2027-01-15'); END;
/
SELECT '15 Jan 2027' AS seen_from, fn_restriction_reason(DATE '2027-02-01') AS reason_for_1_feb FROM dual;
BEGIN pkg_rule_clock.clear_test_date; END;
/
