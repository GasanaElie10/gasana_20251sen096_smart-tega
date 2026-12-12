-- =============================================================================
-- Name     : NDAMUKUNDA Gasana Elie
-- Student  : 20251SEN096 | Group C
-- Project  : Smart-Tega: Bus Overcrowding and Peak-Demand Monitor
-- Phase V  | Script 08 of 08
-- Object   : pkg_smart_tega (PACKAGE BODY)
-- Purpose  : The code of the public procedures declared in the spec (script 01):
--   load_survey_sheet : loads one paper counting sheet with BULK COLLECT +
--                       FORALL, all or nothing (SAVEPOINT / ROLLBACK TO)
--   peak_report       : explicit cursor over route x hour, ranks the most
--                       overcrowded and says where an extra bus is needed
--   Private (hidden, not in the spec, so nobody outside can call them):
--   fn_advice         : turns an occupancy % into an action for the manager
--   print_report_head : prints the report title and column names
-- Run as   : GASANA_ADMIN in c_20251sen096_gasana_stega_db
-- Needs    : scripts 01-07, and the table STG_SURVEY (made by
--            database/dml/07b_load_survey.sql). If it does not exist yet,
--            the block below creates it empty with the same columns.
-- =============================================================================
SET SERVEROUTPUT ON

DECLARE
  v_count PLS_INTEGER;
BEGIN
  SELECT COUNT(*) INTO v_count FROM user_tables WHERE table_name = 'STG_SURVEY';
  IF v_count = 0 THEN
    EXECUTE IMMEDIATE q'[
      CREATE TABLE stg_survey (
        stg_row_no        NUMBER,
        sheet_no          VARCHAR2(4000), survey_date       VARCHAR2(4000),
        trip_start_time   VARCHAR2(4000), route_id          VARCHAR2(4000),
        direction_id      VARCHAR2(4000), bus_type          VARCHAR2(4000),
        capacity_seated   VARCHAR2(4000), capacity_standing VARCHAR2(4000),
        start_load        VARCHAR2(4000), weather           VARCHAR2(4000),
        stop_sequence     VARCHAR2(4000), gtfs_stop_id      VARCHAR2(4000),
        gtfs_stop_name    VARCHAR2(4000), real_stop_name    VARCHAR2(4000),
        time_left         VARCHAR2(4000), boardings         VARCHAR2(4000),
        alightings        VARCHAR2(4000), notes             VARCHAR2(4000)
      ) TABLESPACE smarttega_data]';
    DBMS_OUTPUT.PUT_LINE('STG_SURVEY created empty (load real sheets with 07b).');
  END IF;
END;
/

CREATE OR REPLACE PACKAGE BODY pkg_smart_tega AS

  -- ===========================================================================
  -- PRIVATE: not declared in the spec, so only this body can use them
  -- ===========================================================================

  -- What should the manager do at this occupancy? (uses the spec constants)
  FUNCTION fn_advice (p_pct IN NUMBER) RETURN VARCHAR2 IS
  BEGIN
    RETURN CASE
             WHEN p_pct >  c_overload_pct THEN 'ADD A BUS'
             WHEN p_pct >= c_warning_pct  THEN 'WATCH: nearly full'
             ELSE                              'OK'
           END;
  END fn_advice;

  PROCEDURE print_report_head (p_date_from IN DATE, p_date_to IN DATE) IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE('SMART-TEGA PEAK REPORT  '
      || TO_CHAR(p_date_from, 'YYYY-MM-DD') || ' to '
      || TO_CHAR(p_date_to, 'YYYY-MM-DD')
      || '  (overload above ' || c_overload_pct || ' %)');
    DBMS_OUTPUT.PUT_LINE(RPAD('RANK', 6) || RPAD('ROUTE', 7) || RPAD('HOUR', 7)
      || RPAD('TRIPS', 7) || RPAD('PEAK LOAD', 11) || RPAD('PEAK %', 9)
      || RPAD('FULLEST AFTER STOP', 26) || 'ADVICE');
  END print_report_head;

  -- ===========================================================================
  -- PUBLIC: load_survey_sheet
  -- ===========================================================================
  PROCEDURE load_survey_sheet (
    p_sheet_no       IN  count_trip.sheet_no%TYPE,
    p_count_trip_id  OUT count_trip.count_trip_id%TYPE,
    p_rows_loaded    OUT PLS_INTEGER
  ) IS
    -- one stop of the sheet, already converted to the real column types
    TYPE t_count_rec IS RECORD (
      stop_sequence   passenger_count.stop_sequence%TYPE,
      stop_id         passenger_count.stop_id%TYPE,
      time_left       passenger_count.time_left%TYPE,
      boardings       passenger_count.boardings%TYPE,
      alightings      passenger_count.alightings%TYPE,
      notes           passenger_count.notes%TYPE,
      real_stop_name  stop.stop_name%TYPE,
      running_load    NUMBER
    );
    TYPE t_count_tab IS TABLE OF t_count_rec;

    v_rows        t_count_tab;
    v_head        stg_survey%ROWTYPE;
    v_trip_id     count_trip.trip_id%TYPE;
    v_start_time  count_trip.start_time%TYPE;
    v_start_load  count_trip.start_load%TYPE;
    v_count_id    count_trip.count_trip_id%TYPE;
  BEGIN
    SAVEPOINT sp_sheet;   -- everything of this sheet can be undone from here

    -- 1. the header of the sheet (same on every row; take the first stop)
    BEGIN
      SELECT *
      INTO   v_head
      FROM   stg_survey
      WHERE  TO_NUMBER(sheet_no) = p_sheet_no
      ORDER BY TO_NUMBER(stop_sequence)
      FETCH FIRST 1 ROW ONLY;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(c_err_sheet_not_found,
          'Sheet ' || p_sheet_no || ' has no rows in the survey staging table.');
    END;

    v_start_time := TO_DSINTERVAL('0 ' || SUBSTR(v_head.trip_start_time, 1, 5) || ':00');
    v_start_load := TO_NUMBER(v_head.start_load);

    -- 2. the bus type: add it the first time it appears on a sheet
    MERGE INTO bus_type b
    USING (SELECT v_head.bus_type AS type_name FROM dual) s
    ON    (b.type_name = s.type_name)
    WHEN NOT MATCHED THEN
      INSERT (type_name, seated_capacity, standing_capacity)
      VALUES (v_head.bus_type, TO_NUMBER(v_head.capacity_seated),
              NVL(TO_NUMBER(v_head.capacity_standing), 0));

    -- 3. the GTFS trip: same route + direction, frequency window covering my
    --    start time; if none covers it, the first trip of that direction
    SELECT NVL(
             (SELECT MIN(t.trip_id)
              FROM   trip t JOIN trip_frequency f ON f.trip_id = t.trip_id
              WHERE  t.route_id     = TO_NUMBER(v_head.route_id)
              AND    t.direction_id = TO_NUMBER(v_head.direction_id)
              AND    v_start_time BETWEEN f.start_time AND f.end_time),
             (SELECT MIN(t.trip_id)
              FROM   trip t
              WHERE  t.route_id     = TO_NUMBER(v_head.route_id)
              AND    t.direction_id = TO_NUMBER(v_head.direction_id)))
    INTO   v_trip_id
    FROM   dual;

    IF v_trip_id IS NULL THEN
      RAISE_APPLICATION_ERROR(c_err_bad_parameter,
        'Sheet ' || p_sheet_no || ': route ' || v_head.route_id
        || ' direction ' || v_head.direction_id || ' has no GTFS trip.');
    END IF;

    -- 4. open the counted trip (reuses the standalone procedure)
    prc_start_count_trip(
      p_trip_id       => v_trip_id,
      p_bus_type_name => v_head.bus_type,
      p_sheet_no      => p_sheet_no,
      p_count_date    => TO_DATE(v_head.survey_date, 'YYYY-MM-DD'),
      p_start_time    => v_start_time,
      p_start_load    => v_start_load,
      p_weather       => v_head.weather,
      p_count_trip_id => v_count_id);

    -- 5. BULK COLLECT: all stops of the sheet in one fetch, with the running
    --    load (window function) so every row can be checked before saving
    SELECT TO_NUMBER(s.stop_sequence),
           ts.stop_id,
           CASE WHEN s.time_left IS NOT NULL
                THEN TO_DSINTERVAL('0 ' || SUBSTR(s.time_left, 1, 5) || ':00') END,
           NVL(TO_NUMBER(s.boardings), 0),
           NVL(TO_NUMBER(s.alightings), 0),
           SUBSTR(s.notes, 1, 200),
           SUBSTR(s.real_stop_name, 1, 60),
           v_start_load + SUM(NVL(TO_NUMBER(s.boardings), 0)
                              - NVL(TO_NUMBER(s.alightings), 0))
                          OVER (ORDER BY TO_NUMBER(s.stop_sequence))
    BULK COLLECT INTO v_rows
    FROM   stg_survey s
    LEFT JOIN trip_stop ts
           ON  ts.trip_id       = v_trip_id
           AND ts.stop_sequence = TO_NUMBER(s.stop_sequence)
    WHERE  TO_NUMBER(s.sheet_no) = p_sheet_no
    ORDER BY TO_NUMBER(s.stop_sequence);

    -- 6. check every row before anything is saved
    FOR i IN 1 .. v_rows.COUNT LOOP
      IF v_rows(i).stop_id IS NULL THEN
        RAISE_APPLICATION_ERROR(c_err_stop_not_on_trip,
          'Sheet ' || p_sheet_no || ': stop ' || v_rows(i).stop_sequence
          || ' is not on trip ' || v_trip_id || '.');
      ELSIF v_rows(i).boardings < 0 OR v_rows(i).alightings < 0 THEN
        RAISE_APPLICATION_ERROR(c_err_bad_count,
          'Sheet ' || p_sheet_no || ', stop ' || v_rows(i).stop_sequence
          || ': boardings and alightings must be 0 or more.');
      ELSIF v_rows(i).running_load < 0 THEN
        RAISE_APPLICATION_ERROR(c_err_negative_load,
          'Sheet ' || p_sheet_no || ', stop ' || v_rows(i).stop_sequence
          || ': ' || v_rows(i).alightings || ' got off, but the load would be '
          || v_rows(i).running_load || '. Check the count.');
      END IF;
    END LOOP;

    -- 7. FORALL: save all stops in one round trip to the SQL engine
    FORALL i IN 1 .. v_rows.COUNT
      INSERT INTO passenger_count (count_trip_id, stop_sequence, stop_id,
                                   time_left, boardings, alightings, notes)
      VALUES (v_count_id, v_rows(i).stop_sequence, v_rows(i).stop_id,
              v_rows(i).time_left, v_rows(i).boardings, v_rows(i).alightings,
              v_rows(i).notes);
    p_rows_loaded := SQL%ROWCOUNT;

    -- 8. give a name to "Unknown" stops when I wrote the real name
    FORALL i IN 1 .. v_rows.COUNT
      UPDATE stop
      SET    stop_name = v_rows(i).real_stop_name
      WHERE  stop_id   = v_rows(i).stop_id
      AND    stop_name IS NULL
      AND    v_rows(i).real_stop_name IS NOT NULL;

    p_count_trip_id := v_count_id;
    -- no COMMIT: the caller commits (design answer 5)

  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK TO sp_sheet;   -- nothing of this sheet stays
      p_count_trip_id := NULL;
      p_rows_loaded   := 0;
      IF SQLCODE BETWEEN -20999 AND -20001 THEN
        RAISE;                -- my own error: message is already clear
      ELSE
        RAISE_APPLICATION_ERROR(c_err_unexpected,
          'load_survey_sheet (sheet ' || p_sheet_no || '): ' || SQLERRM);
      END IF;
  END load_survey_sheet;

  -- ===========================================================================
  -- PUBLIC: peak_report (explicit cursor)
  -- ===========================================================================
  PROCEDURE peak_report (
    p_date_from   IN  DATE,
    p_date_to     IN  DATE,
    p_top_n       IN  PLS_INTEGER DEFAULT c_default_top_n,
    p_rows_shown  OUT PLS_INTEGER
  ) IS
    -- every route + hour that was counted, most overcrowded first
    CURSOR cur_route_hours (cp_from DATE, cp_to DATE) IS
      SELECT route_id,
             hour_of_day,
             COUNT(DISTINCT count_trip_id)                           AS trips_counted,
             MAX(load_after_stop)                                    AS peak_load,
             MAX(occupancy_pct)                                      AS peak_pct,
             MAX(stop_name) KEEP (DENSE_RANK LAST ORDER BY occupancy_pct) AS peak_stop
      FROM   vw_stop_load
      WHERE  count_date BETWEEN cp_from AND cp_to
      GROUP BY route_id, hour_of_day
      ORDER BY peak_pct DESC, route_id, hour_of_day;

    v_rec  cur_route_hours%ROWTYPE;
  BEGIN
    p_rows_shown := 0;

    IF p_date_from IS NULL OR p_date_to IS NULL OR p_date_from > p_date_to THEN
      RAISE_APPLICATION_ERROR(c_err_bad_parameter,
        'Date from must not be after date to (got '
        || NVL(TO_CHAR(p_date_from, 'YYYY-MM-DD'), 'nothing') || ' to '
        || NVL(TO_CHAR(p_date_to, 'YYYY-MM-DD'), 'nothing') || ').');
    END IF;
    IF p_top_n IS NULL OR p_top_n < 1 THEN
      RAISE_APPLICATION_ERROR(c_err_bad_parameter,
        'Top N must be 1 or more (got ' || NVL(TO_CHAR(p_top_n), 'nothing') || ').');
    END IF;

    print_report_head(p_date_from, p_date_to);

    OPEN cur_route_hours(p_date_from, p_date_to);
    LOOP
      FETCH cur_route_hours INTO v_rec;
      EXIT WHEN cur_route_hours%NOTFOUND OR p_rows_shown >= p_top_n;

      p_rows_shown := p_rows_shown + 1;
      DBMS_OUTPUT.PUT_LINE(
           RPAD(p_rows_shown, 6)
        || RPAD(v_rec.route_id, 7)
        || RPAD(LPAD(v_rec.hour_of_day, 2, '0') || ':00', 7)
        || RPAD(v_rec.trips_counted, 7)
        || RPAD(v_rec.peak_load, 11)
        || RPAD(v_rec.peak_pct || ' %', 9)
        || RPAD(SUBSTR(v_rec.peak_stop, 1, 24), 26)
        || fn_advice(v_rec.peak_pct));
    END LOOP;
    CLOSE cur_route_hours;

    IF p_rows_shown = 0 THEN
      DBMS_OUTPUT.PUT_LINE('No passenger counts between these dates.');
    END IF;

  EXCEPTION
    WHEN OTHERS THEN
      IF cur_route_hours%ISOPEN THEN
        CLOSE cur_route_hours;
      END IF;
      IF SQLCODE BETWEEN -20999 AND -20001 THEN
        RAISE;
      ELSE
        RAISE_APPLICATION_ERROR(c_err_unexpected, 'peak_report: ' || SQLERRM);
      END IF;
  END peak_report;

END pkg_smart_tega;
/
SHOW ERRORS PACKAGE BODY pkg_smart_tega

-- Proof: spec and body compiled, and nothing in my schema has errors
COLUMN object_name FORMAT A20
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_type IN ('PACKAGE', 'PACKAGE BODY', 'FUNCTION', 'PROCEDURE')
ORDER BY object_type, object_name;

SELECT COUNT(*) AS compile_errors FROM user_errors;
