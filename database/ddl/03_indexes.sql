-- =====================================================================
-- Name       : NDAMUKUNDA Gasana Elie
-- Student ID : 20251SEN096
-- Group      : C
-- Project    : Smart-Tega: Bus Overcrowding and Peak-Demand Monitor
-- Phase      : IV - Task 5: indexes
-- PDB        : c_20251sen096_gasana_stega_db
-- Run as     : GASANA_ADMIN
-- ---------------------------------------------------------------------
-- PART A (run now, F5)        : create the indexes, prove every FK is indexed
-- PART B (run AFTER the data  : execution plan before / after one index
--         load, Task 9)         (an empty table gives no useful plan)
-- All indexes are stored in tablespace SMARTTEGA_IDX.
-- Name convention: idx_<table>_<column>
-- =====================================================================

SELECT USER AS username,
       SYS_CONTEXT('USERENV','CON_NAME') AS pdb_name,
       TO_CHAR(SYSDATE,'YYYY-MM-DD HH24:MI:SS') AS run_at
FROM   dual;

-- =====================================================================
-- PART A
-- =====================================================================

-- ---------------------------------------------------------------------
-- A1. One index per foreign-key column.
-- Oracle does NOT index foreign keys by itself. Without an index, joins
-- are slow and deleting a parent row scans and locks the whole child table.
-- ---------------------------------------------------------------------

-- find all routes of an operator; delete of an AGENCY checks ROUTE quickly
CREATE INDEX idx_route_agency_id ON route (agency_id) TABLESPACE smarttega_idx;

-- SET NULL rule: deleting a FARE must find its routes fast
CREATE INDEX idx_route_fare_id ON route (fare_id) TABLESPACE smarttega_idx;

-- join ROUTE -> TRIP (every report "per route" uses it)
CREATE INDEX idx_trip_route_id ON trip (route_id) TABLESPACE smarttega_idx;

-- join TRIP -> SERVICE_CALENDAR (which trips run on a weekday)
CREATE INDEX idx_trip_service_id ON trip (service_id) TABLESPACE smarttega_idx;

-- join STOP -> TRIP_STOP: "which trips pass this stop?"
CREATE INDEX idx_trip_stop_stop_id ON trip_stop (stop_id) TABLESPACE smarttega_idx;

-- join TRIP -> COUNT_TRIP: counted rides of a scheduled trip
CREATE INDEX idx_count_trip_trip_id ON count_trip (trip_id) TABLESPACE smarttega_idx;

-- join BUS_TYPE -> COUNT_TRIP: capacity of each counted ride
CREATE INDEX idx_count_trip_bus_type_id ON count_trip (bus_type_id) TABLESPACE smarttega_idx;

-- join STOP -> PASSENGER_COUNT: demand per stop
CREATE INDEX idx_passenger_count_stop_id ON passenger_count (stop_id) TABLESPACE smarttega_idx;

-- Already covered, no new index needed (the FK column is the FIRST column
-- of an existing PRIMARY KEY or UNIQUE index, which Oracle can use):
--   trip_frequency.trip_id                    -> pk_trip_frequency (trip_id, start_time)
--   trip_stop.trip_id                         -> pk_trip_stop (trip_id, stop_sequence)
--   passenger_count.count_trip_id             -> pk_passenger_count (count_trip_id, stop_sequence)
--   overload_alert (count_trip_id, stop_seq.) -> uq_overload_alert_count_trip_id

-- ---------------------------------------------------------------------
-- A2. Composite index (two columns)
-- The nightly peak report and the dashboard filter counted rides by date
-- and then by departure hour; one index serves WHERE count_date = ...
-- and ORDER BY count_date, start_time.
-- ---------------------------------------------------------------------
CREATE INDEX idx_count_trip_count_date_start_time
  ON count_trip (count_date, start_time) TABLESPACE smarttega_idx;

-- ---------------------------------------------------------------------
-- A3. Function-based index
-- Stop names are typed in many spellings ("sonatube", "SONATUBES").
-- Searches use UPPER(stop_name) = 'SONATUBES'; a normal index on
-- stop_name cannot be used for that, an index on UPPER(stop_name) can.
-- ---------------------------------------------------------------------
CREATE INDEX idx_stop_stop_name_upper
  ON stop (UPPER(stop_name)) TABLESPACE smarttega_idx;

-- ---------------------------------------------------------------------
-- A4. Proof 1: every index, its columns, type and tablespace
-- ---------------------------------------------------------------------
SET PAGESIZE 200 LINESIZE 160
COLUMN index_name      FORMAT A38
COLUMN table_name      FORMAT A16
COLUMN columns         FORMAT A34
COLUMN index_type      FORMAT A22
COLUMN tablespace_name FORMAT A14
SELECT i.index_name,
       i.table_name,
       (SELECT LISTAGG(c.column_name, ', ') WITHIN GROUP (ORDER BY c.column_position)
        FROM   user_ind_columns c WHERE c.index_name = i.index_name) AS columns,
       i.index_type,
       i.uniqueness,
       i.tablespace_name
FROM   user_indexes i
ORDER  BY i.table_name, i.index_name;

-- Proof 2: every foreign-key column is the first column of some index
-- (expect INDEXED = YES on all 12 rows)
COLUMN fk_name   FORMAT A34
COLUMN fk_column FORMAT A16
SELECT c.constraint_name AS fk_name,
       c.table_name,
       cc.column_name    AS fk_column,
       CASE WHEN EXISTS (SELECT 1 FROM user_ind_columns ic
                         WHERE ic.table_name      = c.table_name
                         AND   ic.column_name     = cc.column_name
                         AND   ic.column_position = 1)
            THEN 'YES' ELSE 'NO' END AS indexed
FROM   user_constraints  c
JOIN   user_cons_columns cc ON cc.constraint_name = c.constraint_name
                           AND cc.position = 1
WHERE  c.constraint_type = 'R'
ORDER  BY c.table_name, c.constraint_name;

-- =====================================================================
-- PART B: execution plan before and after an index
-- Run this part only AFTER the GTFS data is loaded (07_load_tables.sql).
-- To run it alone: select from "-- B1" to the end of the file and press F5.
-- Query: "which trips pass stop X?" on TRIP_STOP (about 2,600 rows).
-- =====================================================================
-- B1. Remove the index for a moment and refresh the statistics
DROP INDEX idx_trip_stop_stop_id;
EXEC DBMS_STATS.GATHER_TABLE_STATS(USER, 'TRIP_STOP');

-- B2. BEFORE: expect TABLE ACCESS FULL (Oracle reads every row)
-- stop 136 is one of the sonatube stops
EXPLAIN PLAN SET STATEMENT_ID = 'before' FOR
  SELECT trip_id, stop_sequence FROM trip_stop
  WHERE  stop_id = 136;
SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY(NULL, 'before', 'BASIC +ROWS +COST'));

-- B3. Create the index again
CREATE INDEX idx_trip_stop_stop_id ON trip_stop (stop_id) TABLESPACE smarttega_idx;
EXEC DBMS_STATS.GATHER_TABLE_STATS(USER, 'TRIP_STOP', cascade => TRUE);

-- B4. AFTER: expect INDEX RANGE SCAN on IDX_TRIP_STOP_STOP_ID, lower cost
EXPLAIN PLAN SET STATEMENT_ID = 'after' FOR
  SELECT trip_id, stop_sequence FROM trip_stop
  WHERE  stop_id = 136;
SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY(NULL, 'after', 'BASIC +ROWS +COST'));
