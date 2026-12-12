-- =============================================================================
-- Name     : NDAMUKUNDA Gasana Elie
-- Student  : 20251SEN096 | Group C
-- Project  : Smart-Tega: Bus Overcrowding and Peak-Demand Monitor
-- Phase V  | Script 03 of 08
-- Object   : fn_stop_on_trip (FUNCTION, type: VALIDATION)
-- Purpose  : Returns 'Y' if the stop sequence really belongs to the GTFS trip
--            that was counted, otherwise 'N'.
--            Stops a count being saved at a stop the bus never passes,
--            e.g. stop 20 on a 13-stop trip.
--            Returns 'Y'/'N' (not BOOLEAN) so it can also be used in SQL.
-- Used by  : prc_record_count, load_survey_sheet
-- Errors   : -20001 counted trip does not exist (NO_DATA_FOUND translated)
-- Run as   : GASANA_ADMIN in c_20251sen096_gasana_stega_db
-- =============================================================================
CREATE OR REPLACE FUNCTION fn_stop_on_trip (
  p_count_trip_id IN count_trip.count_trip_id%TYPE,
  p_stop_sequence IN trip_stop.stop_sequence%TYPE
) RETURN VARCHAR2
IS
  v_trip_id  count_trip.trip_id%TYPE;
  v_found    PLS_INTEGER;
BEGIN
  -- which GTFS trip was counted? (raises NO_DATA_FOUND if none)
  SELECT trip_id
  INTO   v_trip_id
  FROM   count_trip
  WHERE  count_trip_id = p_count_trip_id;

  -- does that trip have this stop sequence?
  SELECT COUNT(*)
  INTO   v_found
  FROM   trip_stop
  WHERE  trip_id       = v_trip_id
  AND    stop_sequence = p_stop_sequence;

  RETURN CASE WHEN v_found > 0 THEN 'Y' ELSE 'N' END;

EXCEPTION
  WHEN NO_DATA_FOUND THEN
    RAISE_APPLICATION_ERROR(pkg_smart_tega.c_err_count_trip_not_found,
      'Counted trip ' || p_count_trip_id || ' does not exist.');
  WHEN OTHERS THEN
    RAISE_APPLICATION_ERROR(pkg_smart_tega.c_err_unexpected,
      'fn_stop_on_trip: ' || SQLERRM);
END fn_stop_on_trip;
/
SHOW ERRORS FUNCTION fn_stop_on_trip
