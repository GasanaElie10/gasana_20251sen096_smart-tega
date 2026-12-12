-- =============================================================================
-- Name     : NDAMUKUNDA Gasana Elie
-- Student  : 20251SEN096 | Group C
-- Project  : Smart-Tega: Bus Overcrowding and Peak-Demand Monitor
-- Phase V  | Script 06 of 08
-- Object   : prc_start_count_trip (PROCEDURE)
-- Purpose  : Opens one counted trip from the header of a paper counting sheet
--            (which GTFS trip, which bus, date, start time, people already on
--            board, weather, sheet number) and gives back its new id.
--            Every stop count of that sheet then points to this id.
-- Params   : IN  p_trip_id .. p_weather   the header of the sheet
--            OUT p_count_trip_id          the new COUNT_TRIP id
-- Errors   : -20004 start load below 0
--            -20005 bus type not in BUS_TYPE
--            -20008 sheet already loaded (DUP_VAL_ON_INDEX translated)
--            -20009 GTFS trip does not exist
-- COMMIT   : none here, the caller commits when the whole sheet is saved
-- Run as   : GASANA_ADMIN in c_20251sen096_gasana_stega_db
-- =============================================================================
CREATE OR REPLACE PROCEDURE prc_start_count_trip (
  p_trip_id        IN  count_trip.trip_id%TYPE,
  p_bus_type_name  IN  bus_type.type_name%TYPE,
  p_sheet_no       IN  count_trip.sheet_no%TYPE,
  p_count_date     IN  count_trip.count_date%TYPE,
  p_start_time     IN  count_trip.start_time%TYPE,
  p_start_load     IN  count_trip.start_load%TYPE,
  p_weather        IN  count_trip.weather%TYPE,
  p_count_trip_id  OUT count_trip.count_trip_id%TYPE
)
IS
  v_bus_type_id  bus_type.bus_type_id%TYPE;
  v_trip_count   PLS_INTEGER;
BEGIN
  -- 1. simple checks first, with clear messages
  IF p_start_load IS NULL OR p_start_load < 0 THEN
    RAISE_APPLICATION_ERROR(pkg_smart_tega.c_err_bad_count,
      'People on board at the start must be 0 or more (got '
      || NVL(TO_CHAR(p_start_load), 'nothing') || ').');
  END IF;

  SELECT COUNT(*) INTO v_trip_count FROM trip WHERE trip_id = p_trip_id;
  IF v_trip_count = 0 THEN
    RAISE_APPLICATION_ERROR(pkg_smart_tega.c_err_bad_parameter,
      'GTFS trip ' || p_trip_id || ' does not exist.');
  END IF;

  -- 2. look up the bus type by its name (NO_DATA_FOUND -> -20005)
  BEGIN
    SELECT bus_type_id
    INTO   v_bus_type_id
    FROM   bus_type
    WHERE  type_name = p_bus_type_name;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(pkg_smart_tega.c_err_unknown_bus_type,
        'Bus type "' || p_bus_type_name || '" is not in BUS_TYPE.');
  END;

  -- 3. save the header and give the new id back
  INSERT INTO count_trip (trip_id, bus_type_id, sheet_no, count_date,
                          start_time, start_load, weather)
  VALUES (p_trip_id, v_bus_type_id, p_sheet_no, p_count_date,
          p_start_time, p_start_load, p_weather)
  RETURNING count_trip_id INTO p_count_trip_id;

EXCEPTION
  WHEN DUP_VAL_ON_INDEX THEN
    RAISE_APPLICATION_ERROR(pkg_smart_tega.c_err_already_recorded,
      'Sheet ' || p_sheet_no || ' was already loaded.');
  WHEN pkg_smart_tega.e_bad_count
    OR pkg_smart_tega.e_bad_parameter
    OR pkg_smart_tega.e_unknown_bus_type THEN
    RAISE;  -- already has a clear message
  WHEN OTHERS THEN
    RAISE_APPLICATION_ERROR(pkg_smart_tega.c_err_unexpected,
      'prc_start_count_trip (sheet ' || p_sheet_no || '): ' || SQLERRM);
END prc_start_count_trip;
/
SHOW ERRORS PROCEDURE prc_start_count_trip
