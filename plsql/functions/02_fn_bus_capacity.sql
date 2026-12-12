-- =============================================================================
-- Name     : NDAMUKUNDA Gasana Elie
-- Student  : 20251SEN096 | Group C
-- Project  : Smart-Tega: Bus Overcrowding and Peak-Demand Monitor
-- Phase V  | Script 02 of 08
-- Object   : fn_bus_capacity (FUNCTION, type: LOOKUP)
-- Purpose  : Returns how many people the bus of a counted trip can carry
--            (seated + standing places from BUS_TYPE).
--            An overload must be judged against the real bus that was counted.
-- Used by  : fn_occupancy_pct callers, prc_record_count, peak_report,
--            and the Phase VI overload trigger.
-- Errors   : -20001 counted trip does not exist (NO_DATA_FOUND translated)
-- Run as   : GASANA_ADMIN in c_20251sen096_gasana_stega_db
-- =============================================================================
CREATE OR REPLACE FUNCTION fn_bus_capacity (
  p_count_trip_id IN count_trip.count_trip_id%TYPE
) RETURN NUMBER
IS
  v_seated    bus_type.seated_capacity%TYPE;
  v_standing  bus_type.standing_capacity%TYPE;
BEGIN
  SELECT b.seated_capacity, b.standing_capacity
  INTO   v_seated, v_standing
  FROM   count_trip c
  JOIN   bus_type   b ON b.bus_type_id = c.bus_type_id
  WHERE  c.count_trip_id = p_count_trip_id;

  RETURN v_seated + v_standing;

EXCEPTION
  WHEN NO_DATA_FOUND THEN
    RAISE_APPLICATION_ERROR(pkg_smart_tega.c_err_count_trip_not_found,
      'Counted trip ' || p_count_trip_id || ' does not exist.');
  WHEN OTHERS THEN
    RAISE_APPLICATION_ERROR(pkg_smart_tega.c_err_unexpected,
      'fn_bus_capacity: ' || SQLERRM);
END fn_bus_capacity;
/
SHOW ERRORS FUNCTION fn_bus_capacity
