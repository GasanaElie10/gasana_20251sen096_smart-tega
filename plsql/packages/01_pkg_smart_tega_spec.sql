-- =============================================================================
-- Name     : NDAMUKUNDA Gasana Elie
-- Student  : 20251SEN096 | Group C
-- Project  : Smart-Tega: Bus Overcrowding and Peak-Demand Monitor
-- Phase V  | Script 01 of 08
-- Object   : pkg_smart_tega (PACKAGE SPECIFICATION)
-- Purpose  : The public part of the package:
--            - constants for values that may change (design answer 3)
--            - my own error numbers and exceptions (design answer 4)
--            - the public procedures load_survey_sheet and peak_report
--            The body (script 08) holds the code and the private helpers.
-- Run as   : GASANA_ADMIN in c_20251sen096_gasana_stega_db
-- Run order: this spec first, because the functions and procedures
--            (scripts 02-07) use its constants and error numbers.
-- =============================================================================
CREATE OR REPLACE PACKAGE pkg_smart_tega AS

  -- ---------------------------------------------------------------------------
  -- Business values that may change: change them here, nowhere else
  -- ---------------------------------------------------------------------------
  c_overload_pct    CONSTANT NUMBER := 100;  -- above this % the bus is overloaded
  c_warning_pct     CONSTANT NUMBER := 85;   -- from this % the bus is nearly full
  c_default_top_n   CONSTANT PLS_INTEGER := 5;  -- rows shown by peak_report

  -- ---------------------------------------------------------------------------
  -- My error numbers (one place, used by every subprogram)
  -- ---------------------------------------------------------------------------
  c_err_unexpected          CONSTANT PLS_INTEGER := -20000;
  c_err_count_trip_not_found CONSTANT PLS_INTEGER := -20001;
  c_err_stop_not_on_trip    CONSTANT PLS_INTEGER := -20002;
  c_err_negative_load       CONSTANT PLS_INTEGER := -20003;
  c_err_bad_count           CONSTANT PLS_INTEGER := -20004;
  c_err_unknown_bus_type    CONSTANT PLS_INTEGER := -20005;
  c_err_sheet_not_found     CONSTANT PLS_INTEGER := -20006;
  c_err_bad_capacity        CONSTANT PLS_INTEGER := -20007;
  c_err_already_recorded    CONSTANT PLS_INTEGER := -20008;
  c_err_bad_parameter       CONSTANT PLS_INTEGER := -20009;

  -- ---------------------------------------------------------------------------
  -- User-defined exceptions, linked to the numbers above so a caller can
  -- catch them by name, e.g.  EXCEPTION WHEN pkg_smart_tega.e_negative_load
  -- ---------------------------------------------------------------------------
  e_count_trip_not_found EXCEPTION;
  PRAGMA EXCEPTION_INIT(e_count_trip_not_found, -20001);

  e_stop_not_on_trip EXCEPTION;
  PRAGMA EXCEPTION_INIT(e_stop_not_on_trip, -20002);

  e_negative_load EXCEPTION;
  PRAGMA EXCEPTION_INIT(e_negative_load, -20003);

  e_bad_count EXCEPTION;
  PRAGMA EXCEPTION_INIT(e_bad_count, -20004);

  e_unknown_bus_type EXCEPTION;
  PRAGMA EXCEPTION_INIT(e_unknown_bus_type, -20005);

  e_sheet_not_found EXCEPTION;
  PRAGMA EXCEPTION_INIT(e_sheet_not_found, -20006);

  e_bad_capacity EXCEPTION;
  PRAGMA EXCEPTION_INIT(e_bad_capacity, -20007);

  e_already_recorded EXCEPTION;
  PRAGMA EXCEPTION_INIT(e_already_recorded, -20008);

  e_bad_parameter EXCEPTION;
  PRAGMA EXCEPTION_INIT(e_bad_parameter, -20009);

  -- ---------------------------------------------------------------------------
  -- Public procedures (code in the body, script 08)
  -- ---------------------------------------------------------------------------

  -- Loads one paper counting sheet from the survey staging table into
  -- COUNT_TRIP and PASSENGER_COUNT, with BULK COLLECT + FORALL.
  -- All or nothing: if one row fails, nothing of this sheet stays.
  -- Does not COMMIT: the caller decides (design answer 5).
  PROCEDURE load_survey_sheet (
    p_sheet_no       IN  count_trip.sheet_no%TYPE,
    p_count_trip_id  OUT count_trip.count_trip_id%TYPE,
    p_rows_loaded    OUT PLS_INTEGER
  );

  -- Ranks the most overcrowded route-hours between two dates with an
  -- explicit cursor, prints them and says where an extra bus is needed.
  PROCEDURE peak_report (
    p_date_from   IN  DATE,
    p_date_to     IN  DATE,
    p_top_n       IN  PLS_INTEGER DEFAULT c_default_top_n,
    p_rows_shown  OUT PLS_INTEGER
  );

END pkg_smart_tega;
/
SHOW ERRORS PACKAGE pkg_smart_tega

-- Proof: the spec compiled
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'PKG_SMART_TEGA'
AND    object_type = 'PACKAGE';
