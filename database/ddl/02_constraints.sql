-- =====================================================================
-- Name       : NDAMUKUNDA Gasana Elie
-- Student ID : 20251SEN096
-- Group      : C
-- Project    : Smart-Tega: Bus Overcrowding and Peak-Demand Monitor
-- Phase      : IV - Task 3 (part 2) + Task 4: UNIQUE, CHECK, FOREIGN KEY
-- PDB        : c_20251sen096_gasana_stega_db
-- Run as     : GASANA_ADMIN (F5 = Run Script), after 01_create_tables.sql
-- ---------------------------------------------------------------------
-- Naming convention (from the Phase IV spec)
--   uq_<table>_<column>   ck_<table>_<column>   fk_<child>_<parent>
-- Every constraint is created ENABLE VALIDATE (Oracle's default),
-- the last query proves it.
-- =====================================================================

SELECT USER AS username,
       SYS_CONTEXT('USERENV','CON_NAME') AS pdb_name,
       TO_CHAR(SYSDATE,'YYYY-MM-DD HH24:MI:SS') AS run_at
FROM   dual;

-- ---------------------------------------------------------------------
-- 1. UNIQUE constraints (their indexes go to SMARTTEGA_IDX)
-- ---------------------------------------------------------------------
ALTER TABLE agency   ADD CONSTRAINT uq_agency_agency_name
  UNIQUE (agency_name) USING INDEX TABLESPACE smarttega_idx;

ALTER TABLE bus_type ADD CONSTRAINT uq_bus_type_type_name
  UNIQUE (type_name) USING INDEX TABLESPACE smarttega_idx;

-- each real place is stored once
ALTER TABLE stop     ADD CONSTRAINT uq_stop_latitude_longitude
  UNIQUE (latitude, longitude) USING INDEX TABLESPACE smarttega_idx;

-- each paper sheet is entered once
ALTER TABLE count_trip ADD CONSTRAINT uq_count_trip_sheet_no
  UNIQUE (sheet_no) USING INDEX TABLESPACE smarttega_idx;

-- at most one alert per stop per counted ride
ALTER TABLE overload_alert ADD CONSTRAINT uq_overload_alert_count_trip_id
  UNIQUE (count_trip_id, stop_sequence) USING INDEX TABLESPACE smarttega_idx;

-- ---------------------------------------------------------------------
-- 2. CHECK constraints (business rules)
-- ---------------------------------------------------------------------
-- FARE
ALTER TABLE fare ADD CONSTRAINT ck_fare_price    CHECK (price > 0);
ALTER TABLE fare ADD CONSTRAINT ck_fare_currency CHECK (currency = 'RWF');

-- SERVICE_CALENDAR: day flags are 0 or 1; calendar cannot end before it starts
ALTER TABLE service_calendar ADD CONSTRAINT ck_service_calendar_monday    CHECK (monday    IN (0,1));
ALTER TABLE service_calendar ADD CONSTRAINT ck_service_calendar_tuesday   CHECK (tuesday   IN (0,1));
ALTER TABLE service_calendar ADD CONSTRAINT ck_service_calendar_wednesday CHECK (wednesday IN (0,1));
ALTER TABLE service_calendar ADD CONSTRAINT ck_service_calendar_thursday  CHECK (thursday  IN (0,1));
ALTER TABLE service_calendar ADD CONSTRAINT ck_service_calendar_friday    CHECK (friday    IN (0,1));
ALTER TABLE service_calendar ADD CONSTRAINT ck_service_calendar_saturday  CHECK (saturday  IN (0,1));
ALTER TABLE service_calendar ADD CONSTRAINT ck_service_calendar_sunday    CHECK (sunday    IN (0,1));
ALTER TABLE service_calendar ADD CONSTRAINT ck_service_calendar_end_date  CHECK (end_date >= start_date);

-- TRIP: only two directions in GTFS
ALTER TABLE trip ADD CONSTRAINT ck_trip_direction_id CHECK (direction_id IN (0,1));

-- TRIP_FREQUENCY
ALTER TABLE trip_frequency ADD CONSTRAINT ck_trip_frequency_end_time     CHECK (end_time > start_time);
ALTER TABLE trip_frequency ADD CONSTRAINT ck_trip_frequency_headway_secs CHECK (headway_secs > 0);

-- STOP: GPS must be inside Kigali
ALTER TABLE stop ADD CONSTRAINT ck_stop_latitude  CHECK (latitude  BETWEEN -2.10 AND -1.80);
ALTER TABLE stop ADD CONSTRAINT ck_stop_longitude CHECK (longitude BETWEEN 29.90 AND 30.30);

-- TRIP_STOP
ALTER TABLE trip_stop ADD CONSTRAINT ck_trip_stop_stop_sequence  CHECK (stop_sequence > 0);
ALTER TABLE trip_stop ADD CONSTRAINT ck_trip_stop_departure_time CHECK (departure_time >= arrival_time);

-- BUS_TYPE: capacities never negative, bus carries at least one person
ALTER TABLE bus_type ADD CONSTRAINT ck_bus_type_seated_capacity   CHECK (seated_capacity >= 0);
ALTER TABLE bus_type ADD CONSTRAINT ck_bus_type_standing_capacity CHECK (standing_capacity >= 0);
ALTER TABLE bus_type ADD CONSTRAINT ck_bus_type_total_capacity    CHECK (seated_capacity + standing_capacity > 0);

-- COUNT_TRIP
ALTER TABLE count_trip ADD CONSTRAINT ck_count_trip_count_date CHECK (count_date >= DATE '2026-01-01');
ALTER TABLE count_trip ADD CONSTRAINT ck_count_trip_start_load CHECK (start_load >= 0);
ALTER TABLE count_trip ADD CONSTRAINT ck_count_trip_weather    CHECK (weather IN ('dry','rain'));

-- PASSENGER_COUNT: counts can never be negative
ALTER TABLE passenger_count ADD CONSTRAINT ck_passenger_count_stop_sequence CHECK (stop_sequence > 0);
ALTER TABLE passenger_count ADD CONSTRAINT ck_passenger_count_boardings     CHECK (boardings  >= 0);
ALTER TABLE passenger_count ADD CONSTRAINT ck_passenger_count_alightings    CHECK (alightings >= 0);

-- OVERLOAD_ALERT: an alert only exists when load is above capacity
ALTER TABLE overload_alert ADD CONSTRAINT ck_overload_alert_capacity       CHECK (capacity > 0);
ALTER TABLE overload_alert ADD CONSTRAINT ck_overload_alert_passenger_load CHECK (passenger_load > capacity);
ALTER TABLE overload_alert ADD CONSTRAINT ck_overload_alert_status         CHECK (status IN ('OPEN','CLOSED'));

-- AUDIT_LOG
ALTER TABLE audit_log ADD CONSTRAINT ck_audit_log_action CHECK (action IN ('INSERT','UPDATE','DELETE'));
ALTER TABLE audit_log ADD CONSTRAINT ck_audit_log_status CHECK (status IN ('ALLOWED','DENIED'));

-- ---------------------------------------------------------------------
-- 3. FOREIGN KEYS with their delete rule (Task 4)
--    No clause = NO ACTION (Oracle's default)
-- ---------------------------------------------------------------------
ALTER TABLE route ADD CONSTRAINT fk_route_agency
  FOREIGN KEY (agency_id) REFERENCES agency (agency_id);                          -- NO ACTION

ALTER TABLE route ADD CONSTRAINT fk_route_fare
  FOREIGN KEY (fare_id) REFERENCES fare (fare_id) ON DELETE SET NULL;             -- SET NULL

ALTER TABLE trip ADD CONSTRAINT fk_trip_route
  FOREIGN KEY (route_id) REFERENCES route (route_id);                             -- NO ACTION

ALTER TABLE trip ADD CONSTRAINT fk_trip_service_calendar
  FOREIGN KEY (service_id) REFERENCES service_calendar (service_id);              -- NO ACTION

ALTER TABLE trip_frequency ADD CONSTRAINT fk_trip_frequency_trip
  FOREIGN KEY (trip_id) REFERENCES trip (trip_id) ON DELETE CASCADE;              -- CASCADE

ALTER TABLE trip_stop ADD CONSTRAINT fk_trip_stop_trip
  FOREIGN KEY (trip_id) REFERENCES trip (trip_id) ON DELETE CASCADE;              -- CASCADE

ALTER TABLE trip_stop ADD CONSTRAINT fk_trip_stop_stop
  FOREIGN KEY (stop_id) REFERENCES stop (stop_id);                                -- NO ACTION

ALTER TABLE count_trip ADD CONSTRAINT fk_count_trip_trip
  FOREIGN KEY (trip_id) REFERENCES trip (trip_id);                                -- NO ACTION

ALTER TABLE count_trip ADD CONSTRAINT fk_count_trip_bus_type
  FOREIGN KEY (bus_type_id) REFERENCES bus_type (bus_type_id);                    -- NO ACTION

ALTER TABLE passenger_count ADD CONSTRAINT fk_passenger_count_count_trip
  FOREIGN KEY (count_trip_id) REFERENCES count_trip (count_trip_id)
  ON DELETE CASCADE;                                                              -- CASCADE

ALTER TABLE passenger_count ADD CONSTRAINT fk_passenger_count_stop
  FOREIGN KEY (stop_id) REFERENCES stop (stop_id);                                -- NO ACTION

ALTER TABLE overload_alert ADD CONSTRAINT fk_overload_alert_passenger_count
  FOREIGN KEY (count_trip_id, stop_sequence)
  REFERENCES passenger_count (count_trip_id, stop_sequence)
  ON DELETE CASCADE;                                                              -- CASCADE

-- ---------------------------------------------------------------------
-- 4. Rename the NOT NULL constraints Oracle creates by itself for
--    IDENTITY columns (bus_type_id, stop_id, audit_id, count_trip_id,
--    alert_id). Oracle names them SYS_C..., which the spec forbids, so
--    each one becomes nn_<table>_<column>. The SYS_C numbers differ on
--    every database, so the block finds them in the data dictionary.
-- ---------------------------------------------------------------------
SET SERVEROUTPUT ON
DECLARE
  v_col  VARCHAR2(128);
  v_new  VARCHAR2(128);
BEGIN
  FOR c IN (SELECT constraint_name, table_name, search_condition_vc
            FROM   user_constraints
            WHERE  constraint_type = 'C'
            AND    constraint_name LIKE 'SYS\_C%' ESCAPE '\') LOOP
    v_col := REGEXP_SUBSTR(c.search_condition_vc, '"([^"]+)"', 1, 1, NULL, 1);
    v_new := 'NN_' || c.table_name || '_' || v_col;
    EXECUTE IMMEDIATE 'ALTER TABLE ' || c.table_name ||
                      ' RENAME CONSTRAINT ' || c.constraint_name || ' TO ' || v_new;
    DBMS_OUTPUT.PUT_LINE(c.constraint_name || ' renamed to ' || v_new);
  END LOOP;
END;
/

-- ---------------------------------------------------------------------
-- 5. Proof: status of every constraint (Task 3 asks for this)
--    Expect: STATUS = ENABLED, VALIDATED = VALIDATED, and no SYS_C names
-- ---------------------------------------------------------------------
SET PAGESIZE 200 LINESIZE 140   -- one header for the whole list
COLUMN constraint_name FORMAT A34
COLUMN table_name      FORMAT A16
COLUMN type            FORMAT A11
COLUMN delete_rule     FORMAT A11
SELECT constraint_name,
       table_name,
       DECODE(constraint_type,'P','PRIMARY KEY','R','FOREIGN KEY',
                              'U','UNIQUE','C','CHECK/NN') AS type,
       status,
       validated,
       delete_rule
FROM   user_constraints
WHERE  table_name NOT LIKE 'BIN$%'
ORDER  BY table_name, constraint_type, constraint_name;

-- Summary by type, and a count of any system-named constraint (must be 0)
SELECT DECODE(constraint_type,'P','PRIMARY KEY','R','FOREIGN KEY',
                              'U','UNIQUE','C','CHECK/NOT NULL') AS type,
       COUNT(*) AS how_many,
       SUM(CASE WHEN status = 'ENABLED' AND validated = 'VALIDATED' THEN 1 ELSE 0 END) AS enabled_validated
FROM   user_constraints
GROUP  BY constraint_type
ORDER  BY 1;

SELECT COUNT(*) AS system_named_constraints
FROM   user_constraints
WHERE  constraint_name LIKE 'SYS\_C%' ESCAPE '\';
