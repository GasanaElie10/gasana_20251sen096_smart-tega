-- =============================================================================
-- Name     : NDAMUKUNDA Gasana Elie
-- Student  : 20251SEN096 | Group C
-- Project  : Smart-Tega: Bus Overcrowding and Peak-Demand Monitor
-- Phase VI | Script 06: compound trigger on PASSENGER_COUNT (Task 3)
-- Purpose  : One trigger, three timing points:
--   BEFORE STATEMENT : the weekday/holiday rule + audit row (pkg_audit)
--   AFTER EACH ROW   : remember which counted trips were touched
--   AFTER STATEMENT  : for those trips, calculate the load after every stop
--                      - refuse the statement if a load becomes negative
--                      - create an OVERLOAD_ALERT where load > capacity
-- Why compound (report question 2):
--   The load is a running total over ALL stops of the trip, so it must be
--   read from PASSENGER_COUNT itself. A simple row-level trigger that reads
--   its own table fails with ORA-04091 (table is mutating). A simple
--   statement-level trigger can read the table but does not know which rows
--   changed. The compound trigger collects the trip ids per row (in memory
--   shared by its sections) and reads the table AFTER STATEMENT, when
--   reading it is allowed.
-- Run as   : GASANA_ADMIN in c_20251sen096_gasana_stega_db
-- =============================================================================
CREATE OR REPLACE TRIGGER trg_passenger_count_compound
  FOR INSERT OR UPDATE OR DELETE ON passenger_count
  COMPOUND TRIGGER

  -- counted trips touched by this statement (index = count_trip_id, no repeats)
  TYPE t_trip_set IS TABLE OF BOOLEAN INDEX BY PLS_INTEGER;
  g_trips  t_trip_set;

  BEFORE STATEMENT IS
  BEGIN
    pkg_audit.check_rule('PASSENGER_COUNT',
      CASE WHEN INSERTING THEN 'INSERT' WHEN UPDATING THEN 'UPDATE' ELSE 'DELETE' END);
    g_trips.DELETE;
  END BEFORE STATEMENT;

  AFTER EACH ROW IS
  BEGIN
    -- only remember the id: reading PASSENGER_COUNT here would be ORA-04091
    IF INSERTING OR UPDATING THEN
      g_trips(:NEW.count_trip_id) := TRUE;
    END IF;
  END AFTER EACH ROW;

  AFTER STATEMENT IS
    v_id   PLS_INTEGER := g_trips.FIRST;
  BEGIN
    WHILE v_id IS NOT NULL LOOP

      -- 1. no stop may end with a negative load
      FOR r IN (SELECT stop_sequence, load_after_stop
                FROM   vw_stop_load
                WHERE  count_trip_id   = v_id
                AND    load_after_stop < 0
                ORDER  BY stop_sequence
                FETCH FIRST 1 ROW ONLY) LOOP
        RAISE_APPLICATION_ERROR(pkg_smart_tega.c_err_negative_load,
          'Counted trip ' || v_id || ', stop ' || r.stop_sequence
          || ': the load would be ' || r.load_after_stop
          || ' (more people got off than were on board). Check the count.');
      END LOOP;

      -- 2. an overload alert for every stop above capacity (once per stop)
      INSERT INTO overload_alert (count_trip_id, stop_sequence,
                                  passenger_load, capacity)
      SELECT l.count_trip_id, l.stop_sequence, l.load_after_stop, l.capacity
      FROM   vw_stop_load l
      WHERE  l.count_trip_id  = v_id
      AND    l.occupancy_pct  > pkg_smart_tega.c_overload_pct
      AND    NOT EXISTS (SELECT 1
                         FROM   overload_alert a
                         WHERE  a.count_trip_id = l.count_trip_id
                         AND    a.stop_sequence = l.stop_sequence);

      v_id := g_trips.NEXT(v_id);
    END LOOP;
    g_trips.DELETE;
  END AFTER STATEMENT;

END trg_passenger_count_compound;
/
SHOW ERRORS TRIGGER trg_passenger_count_compound

-- Proof: all Phase VI triggers exist and are enabled
COLUMN trigger_name  FORMAT A30
COLUMN table_name    FORMAT A16
COLUMN trigger_type  FORMAT A16
SELECT trigger_name, table_name, trigger_type, status
FROM   user_triggers
ORDER  BY table_name;

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_type = 'TRIGGER'
ORDER  BY object_name;
