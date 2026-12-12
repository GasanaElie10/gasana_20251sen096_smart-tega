-- =============================================================================
-- Name     : NDAMUKUNDA Gasana Elie
-- Student  : 20251SEN096 | Group C
-- Project  : Smart-Tega: Bus Overcrowding and Peak-Demand Monitor
-- Phase V  | Script 05 of 08
-- Object   : fn_occupancy_pct (FUNCTION, type: CALCULATION)
-- Purpose  : Load / capacity x 100, rounded to 1 decimal.
--            One number the manager understands: 116 means 16 % over capacity.
--            Compare it with pkg_smart_tega.c_overload_pct (100) and
--            c_warning_pct (85) instead of writing those numbers in code.
-- Used by  : prc_record_count, peak_report, analytics, the dashboard
-- Errors   : -20007 capacity is empty, 0 or negative (avoids ZERO_DIVIDE)
--            -20003 load is negative
-- Run as   : GASANA_ADMIN in c_20251sen096_gasana_stega_db
-- =============================================================================
CREATE OR REPLACE FUNCTION fn_occupancy_pct (
  p_load      IN NUMBER,
  p_capacity  IN NUMBER
) RETURN NUMBER
IS
BEGIN
  IF p_capacity IS NULL OR p_capacity <= 0 THEN
    RAISE_APPLICATION_ERROR(pkg_smart_tega.c_err_bad_capacity,
      'Bus capacity must be more than 0 (got '
      || NVL(TO_CHAR(p_capacity), 'nothing') || ').');
  END IF;

  IF p_load < 0 THEN
    RAISE_APPLICATION_ERROR(pkg_smart_tega.c_err_negative_load,
      'Load cannot be negative (got ' || p_load || ').');
  END IF;

  RETURN ROUND(p_load / p_capacity * 100, 1);

EXCEPTION
  WHEN pkg_smart_tega.e_bad_capacity OR pkg_smart_tega.e_negative_load THEN
    RAISE;  -- already has a clear message
  WHEN OTHERS THEN
    RAISE_APPLICATION_ERROR(pkg_smart_tega.c_err_unexpected,
      'fn_occupancy_pct: ' || SQLERRM);
END fn_occupancy_pct;
/
SHOW ERRORS FUNCTION fn_occupancy_pct
