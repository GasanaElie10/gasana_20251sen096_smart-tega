-- =============================================================================
-- Name     : NDAMUKUNDA Gasana Elie
-- Student  : 20251SEN096 | Group C
-- Project  : Smart-Tega: Bus Overcrowding and Peak-Demand Monitor
-- Phase V  | Script 07 of 08
-- Object   : prc_record_count (PROCEDURE)
-- Purpose  : Saves the ON/OFF count of one stop of a counted trip, safely:
--            - the stop must be on the trip         (fn_stop_on_trip)
--            - the load can never become negative
--            and gives back the new load and the occupancy %.
-- Params   : IN     p_count_trip_id, p_stop_sequence, p_boardings,
--                   p_alightings, p_time_left, p_notes
--            IN OUT p_load           in : people on board before this stop
--                                    (NULL = calculate it with fn_bus_load)
--                                    out: people on board after this stop
--            OUT    p_occupancy_pct  new load / capacity x 100
-- Errors   : -20002 stop not on the trip, -20003 negative load,
--            -20004 negative ON/OFF, -20008 stop already counted,
--            -20001 counted trip does not exist (from the functions)
-- COMMIT   : none here, the caller commits when the whole trip is saved
-- Run as   : GASANA_ADMIN in c_20251sen096_gasana_stega_db
-- =============================================================================
CREATE OR REPLACE PROCEDURE prc_record_count (
  p_count_trip_id  IN     passenger_count.count_trip_id%TYPE,
  p_stop_sequence  IN     passenger_count.stop_sequence%TYPE,
  p_boardings      IN     passenger_count.boardings%TYPE,
  p_alightings     IN     passenger_count.alightings%TYPE,
  p_time_left      IN     passenger_count.time_left%TYPE DEFAULT NULL,
  p_notes          IN     passenger_count.notes%TYPE     DEFAULT NULL,
  p_load           IN OUT NUMBER,
  p_occupancy_pct  OUT    NUMBER
)
IS
  v_trip_id   count_trip.trip_id%TYPE;
  v_stop_id   trip_stop.stop_id%TYPE;
  v_stops     PLS_INTEGER;
  v_new_load  NUMBER;
BEGIN
  -- 1. counts must be 0 or more
  IF NVL(p_boardings, -1) < 0 OR NVL(p_alightings, -1) < 0 THEN
    RAISE_APPLICATION_ERROR(pkg_smart_tega.c_err_bad_count,
      'Boardings and alightings must be 0 or more (got ON '
      || NVL(TO_CHAR(p_boardings), 'nothing') || ', OFF '
      || NVL(TO_CHAR(p_alightings), 'nothing') || ').');
  END IF;

  -- 2. the stop must be on the trip (also raises -20001 if no such trip)
  IF fn_stop_on_trip(p_count_trip_id, p_stop_sequence) = 'N' THEN
    SELECT c.trip_id, COUNT(ts.stop_sequence)
    INTO   v_trip_id, v_stops
    FROM   count_trip c
    LEFT JOIN trip_stop ts ON ts.trip_id = c.trip_id
    WHERE  c.count_trip_id = p_count_trip_id
    GROUP BY c.trip_id;

    RAISE_APPLICATION_ERROR(pkg_smart_tega.c_err_stop_not_on_trip,
      'Stop ' || p_stop_sequence || ' is not on trip ' || v_trip_id
      || ' (this trip has ' || v_stops || ' stops).');
  END IF;

  -- 3. load before this stop: from the caller, or calculated
  IF p_load IS NULL THEN
    p_load := fn_bus_load(p_count_trip_id, p_stop_sequence - 1);
  END IF;

  v_new_load := p_load + p_boardings - p_alightings;
  IF v_new_load < 0 THEN
    RAISE_APPLICATION_ERROR(pkg_smart_tega.c_err_negative_load,
      'Only ' || p_load || ' people on board at stop ' || p_stop_sequence
      || ', but ' || p_alightings || ' got off. Check the count.');
  END IF;

  -- 4. the real stop of this trip at this sequence
  SELECT ts.stop_id
  INTO   v_stop_id
  FROM   count_trip c
  JOIN   trip_stop  ts ON ts.trip_id = c.trip_id
  WHERE  c.count_trip_id   = p_count_trip_id
  AND    ts.stop_sequence  = p_stop_sequence;

  -- 5. save the count
  INSERT INTO passenger_count (count_trip_id, stop_sequence, stop_id,
                               time_left, boardings, alightings, notes)
  VALUES (p_count_trip_id, p_stop_sequence, v_stop_id,
          p_time_left, p_boardings, p_alightings, p_notes);

  -- 6. give back the new load and how full the bus is
  p_load          := v_new_load;
  p_occupancy_pct := fn_occupancy_pct(v_new_load, fn_bus_capacity(p_count_trip_id));

EXCEPTION
  WHEN DUP_VAL_ON_INDEX THEN
    RAISE_APPLICATION_ERROR(pkg_smart_tega.c_err_already_recorded,
      'Stop ' || p_stop_sequence || ' of counted trip ' || p_count_trip_id
      || ' was already counted.');
  WHEN pkg_smart_tega.e_bad_count
    OR pkg_smart_tega.e_stop_not_on_trip
    OR pkg_smart_tega.e_negative_load
    OR pkg_smart_tega.e_count_trip_not_found
    OR pkg_smart_tega.e_bad_capacity THEN
    RAISE;  -- already has a clear message
  WHEN OTHERS THEN
    RAISE_APPLICATION_ERROR(pkg_smart_tega.c_err_unexpected,
      'prc_record_count (trip ' || p_count_trip_id || ', stop '
      || p_stop_sequence || '): ' || SQLERRM);
END prc_record_count;
/
SHOW ERRORS PROCEDURE prc_record_count
