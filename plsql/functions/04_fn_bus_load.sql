-- =============================================================================
-- Name     : NDAMUKUNDA Gasana Elie
-- Student  : 20251SEN096 | Group C
-- Project  : Smart-Tega: Bus Overcrowding and Peak-Demand Monitor
-- Phase V  | Script 04 of 08
-- Object   : fn_bus_load (FUNCTION, type: CALCULATION)
-- Purpose  : People on board after a stop of a counted trip:
--              start load + all boardings - all alightings up to that stop.
--            The manager needs the load, not only who got on and off.
--            If no stop is counted yet, the result is the start load.
-- Used by  : peak_report, the Phase VI overload trigger, the dashboard
-- Errors   : -20001 counted trip does not exist (NO_DATA_FOUND translated)
--            -20003 the counts give a negative load (more got off than were on)
-- Run as   : GASANA_ADMIN in c_20251sen096_gasana_stega_db
-- =============================================================================
CREATE OR REPLACE FUNCTION fn_bus_load (
  p_count_trip_id IN passenger_count.count_trip_id%TYPE,
  p_stop_sequence IN passenger_count.stop_sequence%TYPE
) RETURN NUMBER
IS
  v_start_load  count_trip.start_load%TYPE;
  v_change      NUMBER;
  v_load        NUMBER;
BEGIN
  -- people already on board when counting started
  SELECT start_load
  INTO   v_start_load
  FROM   count_trip
  WHERE  count_trip_id = p_count_trip_id;

  -- net change from the first stop up to this stop (0 if none counted yet)
  SELECT NVL(SUM(boardings - alightings), 0)
  INTO   v_change
  FROM   passenger_count
  WHERE  count_trip_id  = p_count_trip_id
  AND    stop_sequence <= p_stop_sequence;

  v_load := v_start_load + v_change;

  IF v_load < 0 THEN
    RAISE_APPLICATION_ERROR(pkg_smart_tega.c_err_negative_load,
      'Load after stop ' || p_stop_sequence || ' of counted trip '
      || p_count_trip_id || ' would be ' || v_load
      || ': more people got off than were on board. Check the count.');
  END IF;

  RETURN v_load;

EXCEPTION
  WHEN NO_DATA_FOUND THEN
    RAISE_APPLICATION_ERROR(pkg_smart_tega.c_err_count_trip_not_found,
      'Counted trip ' || p_count_trip_id || ' does not exist.');
  WHEN pkg_smart_tega.e_negative_load THEN
    RAISE;  -- already has a clear message
  WHEN OTHERS THEN
    RAISE_APPLICATION_ERROR(pkg_smart_tega.c_err_unexpected,
      'fn_bus_load: ' || SQLERRM);
END fn_bus_load;
/
SHOW ERRORS FUNCTION fn_bus_load
