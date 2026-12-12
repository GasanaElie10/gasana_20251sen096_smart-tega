-- =====================================================================
-- Name       : NDAMUKUNDA Gasana Elie
-- Student ID : 20251SEN096
-- Group      : C
-- Project    : Smart-Tega: Bus Overcrowding and Peak-Demand Monitor
-- Phase      : IV - Task 7: load the raw GTFS files into staging tables
-- PDB        : c_20251sen096_gasana_stega_db
-- Run as     : GASANA_ADMIN (F5)
-- ---------------------------------------------------------------------
-- Method: EXTERNAL TABLES (one of the 3 methods the spec allows).
--   1. A DIRECTORY object lets Oracle read a byte-identical copy of
--      data/raw/kigali_gtfs (see Step 1 for why a copy is used).
--   2. One external table per GTFS file: Oracle reads the .txt file
--      directly; the raw file is never changed.
--   3. Each external table is copied into a real staging table (stg_...)
--      that the cleaning step (06_clean.sql) works on.
-- Every staging column is VARCHAR2 (text), so no row can be rejected.
-- Not loaded: shapes.txt (map drawing points, dropped in Phase II) and
-- calendar_dates.txt (empty).
-- Technical notes:
--   * Every record ends with CR+LF (0x0D0A). 14 route descriptions contain
--     a bare line feed inside quotes; because the record delimiter is
--     CR+LF, those descriptions stay in one record.
--   * routes.txt contains accented letters, so the files are read as UTF-8.
--   * NOBADFILE / NOLOGFILE: Oracle writes nothing into the raw-data folder.
-- =====================================================================

SET SERVEROUTPUT ON
SELECT USER AS username,
       SYS_CONTEXT('USERENV','CON_NAME') AS pdb_name,
       TO_CHAR(SYSDATE,'YYYY-MM-DD HH24:MI:SS') AS run_at
FROM   dual;

-- Step 1: the folder Oracle reads the files from.
-- WHY A LOAD FOLDER: Oracle runs as the Windows service account
-- NT SERVICE\OracleServiceFREE, which may not read inside the private
-- user profile (C:\Users\GASANA\...): it fails with KUP-04040 / KUP-04027.
-- So a byte-identical COPY of the 9 raw files is placed in a folder Oracle
-- already owns. The originals in data/raw/ stay untouched.
-- Do this ONCE in PowerShell before running this script:
--   $src = "<project>\data\raw\kigali_gtfs"
--   $dst = "C:\app\GASANA\product\26ai\smarttega_load\kigali_gtfs"
--   New-Item -ItemType Directory -Force $dst
--   Copy-Item "$src\*.txt" $dst -Exclude shapes.txt,calendar_dates.txt
--   Get-FileHash "$src\stops.txt","$dst\stops.txt"   # same hash = same file
CREATE OR REPLACE DIRECTORY gtfs_dir AS
  'C:\app\GASANA\product\26ai\smarttega_load\kigali_gtfs';

-- Step 2: re-run safety: drop old external and staging tables
BEGIN
  FOR t IN (SELECT table_name FROM user_tables
            WHERE table_name LIKE 'EXT_%' OR table_name LIKE 'STG_%') LOOP
    EXECUTE IMMEDIATE 'DROP TABLE ' || t.table_name || ' PURGE';
    DBMS_OUTPUT.PUT_LINE('Dropped old table ' || t.table_name);
  END LOOP;
END;
/

-- Step 3: one external table per file (all columns text)

-- agency.txt
CREATE TABLE ext_agency (
  agency_id        VARCHAR2(4000),
  agency_name      VARCHAR2(4000),
  agency_url       VARCHAR2(4000),
  agency_timezone  VARCHAR2(4000)
)
ORGANIZATION EXTERNAL (
  TYPE ORACLE_LOADER
  DEFAULT DIRECTORY gtfs_dir
  ACCESS PARAMETERS (
    RECORDS DELIMITED BY 0x'0D0A'
    CHARACTERSET AL32UTF8
    SKIP 1
    NOBADFILE NOLOGFILE NODISCARDFILE
    FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
    MISSING FIELD VALUES ARE NULL
    (
      agency_id        CHAR(4000),
      agency_name      CHAR(4000),
      agency_url       CHAR(4000),
      agency_timezone  CHAR(4000)
    )
  )
  LOCATION ('agency.txt')
)
REJECT LIMIT UNLIMITED;

-- routes.txt
CREATE TABLE ext_routes (
  route_id         VARCHAR2(4000),
  agency_id        VARCHAR2(4000),
  route_short_name VARCHAR2(4000),
  route_long_name  VARCHAR2(4000),
  route_type       VARCHAR2(4000),
  route_desc       VARCHAR2(4000)
)
ORGANIZATION EXTERNAL (
  TYPE ORACLE_LOADER
  DEFAULT DIRECTORY gtfs_dir
  ACCESS PARAMETERS (
    RECORDS DELIMITED BY 0x'0D0A'
    CHARACTERSET AL32UTF8
    SKIP 1
    NOBADFILE NOLOGFILE NODISCARDFILE
    FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
    MISSING FIELD VALUES ARE NULL
    (
      route_id         CHAR(4000),
      agency_id        CHAR(4000),
      route_short_name CHAR(4000),
      route_long_name  CHAR(4000),
      route_type       CHAR(4000),
      route_desc       CHAR(4000)
    )
  )
  LOCATION ('routes.txt')
)
REJECT LIMIT UNLIMITED;

-- fare_attributes.txt
CREATE TABLE ext_fare_attributes (
  fare_id          VARCHAR2(4000),
  price            VARCHAR2(4000),
  currency_type    VARCHAR2(4000),
  payment_method   VARCHAR2(4000),
  transfers        VARCHAR2(4000),
  agency_id        VARCHAR2(4000)
)
ORGANIZATION EXTERNAL (
  TYPE ORACLE_LOADER
  DEFAULT DIRECTORY gtfs_dir
  ACCESS PARAMETERS (
    RECORDS DELIMITED BY 0x'0D0A'
    CHARACTERSET AL32UTF8
    SKIP 1
    NOBADFILE NOLOGFILE NODISCARDFILE
    FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
    MISSING FIELD VALUES ARE NULL
    (
      fare_id          CHAR(4000),
      price            CHAR(4000),
      currency_type    CHAR(4000),
      payment_method   CHAR(4000),
      transfers        CHAR(4000),
      agency_id        CHAR(4000)
    )
  )
  LOCATION ('fare_attributes.txt')
)
REJECT LIMIT UNLIMITED;

-- fare_rules.txt
CREATE TABLE ext_fare_rules (
  fare_id          VARCHAR2(4000),
  route_id         VARCHAR2(4000)
)
ORGANIZATION EXTERNAL (
  TYPE ORACLE_LOADER
  DEFAULT DIRECTORY gtfs_dir
  ACCESS PARAMETERS (
    RECORDS DELIMITED BY 0x'0D0A'
    CHARACTERSET AL32UTF8
    SKIP 1
    NOBADFILE NOLOGFILE NODISCARDFILE
    FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
    MISSING FIELD VALUES ARE NULL
    (
      fare_id          CHAR(4000),
      route_id         CHAR(4000)
    )
  )
  LOCATION ('fare_rules.txt')
)
REJECT LIMIT UNLIMITED;

-- calendar.txt
CREATE TABLE ext_calendar (
  service_id       VARCHAR2(4000),
  monday           VARCHAR2(4000),
  tuesday          VARCHAR2(4000),
  wednesday        VARCHAR2(4000),
  thursday         VARCHAR2(4000),
  friday           VARCHAR2(4000),
  saturday         VARCHAR2(4000),
  sunday           VARCHAR2(4000),
  start_date       VARCHAR2(4000),
  end_date         VARCHAR2(4000)
)
ORGANIZATION EXTERNAL (
  TYPE ORACLE_LOADER
  DEFAULT DIRECTORY gtfs_dir
  ACCESS PARAMETERS (
    RECORDS DELIMITED BY 0x'0D0A'
    CHARACTERSET AL32UTF8
    SKIP 1
    NOBADFILE NOLOGFILE NODISCARDFILE
    FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
    MISSING FIELD VALUES ARE NULL
    (
      service_id       CHAR(4000),
      monday           CHAR(4000),
      tuesday          CHAR(4000),
      wednesday        CHAR(4000),
      thursday         CHAR(4000),
      friday           CHAR(4000),
      saturday         CHAR(4000),
      sunday           CHAR(4000),
      start_date       CHAR(4000),
      end_date         CHAR(4000)
    )
  )
  LOCATION ('calendar.txt')
)
REJECT LIMIT UNLIMITED;

-- trips.txt
CREATE TABLE ext_trips (
  route_id         VARCHAR2(4000),
  service_id       VARCHAR2(4000),
  trip_id          VARCHAR2(4000),
  direction_id     VARCHAR2(4000),
  shape_id         VARCHAR2(4000)
)
ORGANIZATION EXTERNAL (
  TYPE ORACLE_LOADER
  DEFAULT DIRECTORY gtfs_dir
  ACCESS PARAMETERS (
    RECORDS DELIMITED BY 0x'0D0A'
    CHARACTERSET AL32UTF8
    SKIP 1
    NOBADFILE NOLOGFILE NODISCARDFILE
    FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
    MISSING FIELD VALUES ARE NULL
    (
      route_id         CHAR(4000),
      service_id       CHAR(4000),
      trip_id          CHAR(4000),
      direction_id     CHAR(4000),
      shape_id         CHAR(4000)
    )
  )
  LOCATION ('trips.txt')
)
REJECT LIMIT UNLIMITED;

-- frequencies.txt
CREATE TABLE ext_frequencies (
  trip_id          VARCHAR2(4000),
  start_time       VARCHAR2(4000),
  end_time         VARCHAR2(4000),
  headway_secs     VARCHAR2(4000)
)
ORGANIZATION EXTERNAL (
  TYPE ORACLE_LOADER
  DEFAULT DIRECTORY gtfs_dir
  ACCESS PARAMETERS (
    RECORDS DELIMITED BY 0x'0D0A'
    CHARACTERSET AL32UTF8
    SKIP 1
    NOBADFILE NOLOGFILE NODISCARDFILE
    FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
    MISSING FIELD VALUES ARE NULL
    (
      trip_id          CHAR(4000),
      start_time       CHAR(4000),
      end_time         CHAR(4000),
      headway_secs     CHAR(4000)
    )
  )
  LOCATION ('frequencies.txt')
)
REJECT LIMIT UNLIMITED;

-- stops.txt
CREATE TABLE ext_stops (
  stop_id          VARCHAR2(4000),
  stop_name        VARCHAR2(4000),
  stop_lat         VARCHAR2(4000),
  stop_lon         VARCHAR2(4000)
)
ORGANIZATION EXTERNAL (
  TYPE ORACLE_LOADER
  DEFAULT DIRECTORY gtfs_dir
  ACCESS PARAMETERS (
    RECORDS DELIMITED BY 0x'0D0A'
    CHARACTERSET AL32UTF8
    SKIP 1
    NOBADFILE NOLOGFILE NODISCARDFILE
    FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
    MISSING FIELD VALUES ARE NULL
    (
      stop_id          CHAR(4000),
      stop_name        CHAR(4000),
      stop_lat         CHAR(4000),
      stop_lon         CHAR(4000)
    )
  )
  LOCATION ('stops.txt')
)
REJECT LIMIT UNLIMITED;

-- stop_times.txt
CREATE TABLE ext_stop_times (
  trip_id          VARCHAR2(4000),
  arrival_time     VARCHAR2(4000),
  departure_time   VARCHAR2(4000),
  stop_id          VARCHAR2(4000),
  stop_sequence    VARCHAR2(4000)
)
ORGANIZATION EXTERNAL (
  TYPE ORACLE_LOADER
  DEFAULT DIRECTORY gtfs_dir
  ACCESS PARAMETERS (
    RECORDS DELIMITED BY 0x'0D0A'
    CHARACTERSET AL32UTF8
    SKIP 1
    NOBADFILE NOLOGFILE NODISCARDFILE
    FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
    MISSING FIELD VALUES ARE NULL
    (
      trip_id          CHAR(4000),
      arrival_time     CHAR(4000),
      departure_time   CHAR(4000),
      stop_id          CHAR(4000),
      stop_sequence    CHAR(4000)
    )
  )
  LOCATION ('stop_times.txt')
)
REJECT LIMIT UNLIMITED;

-- Step 4: copy every external table into a staging table.
-- stg_row_no = line order in the file (1 = first data line), kept for tracing.
CREATE TABLE stg_agency TABLESPACE smarttega_data AS
  SELECT ROWNUM AS stg_row_no, e.* FROM ext_agency e;
CREATE TABLE stg_routes TABLESPACE smarttega_data AS
  SELECT ROWNUM AS stg_row_no, e.* FROM ext_routes e;
CREATE TABLE stg_fare_attributes TABLESPACE smarttega_data AS
  SELECT ROWNUM AS stg_row_no, e.* FROM ext_fare_attributes e;
CREATE TABLE stg_fare_rules TABLESPACE smarttega_data AS
  SELECT ROWNUM AS stg_row_no, e.* FROM ext_fare_rules e;
CREATE TABLE stg_calendar TABLESPACE smarttega_data AS
  SELECT ROWNUM AS stg_row_no, e.* FROM ext_calendar e;
CREATE TABLE stg_trips TABLESPACE smarttega_data AS
  SELECT ROWNUM AS stg_row_no, e.* FROM ext_trips e;
CREATE TABLE stg_frequencies TABLESPACE smarttega_data AS
  SELECT ROWNUM AS stg_row_no, e.* FROM ext_frequencies e;
CREATE TABLE stg_stops TABLESPACE smarttega_data AS
  SELECT ROWNUM AS stg_row_no, e.* FROM ext_stops e;
CREATE TABLE stg_stop_times TABLESPACE smarttega_data AS
  SELECT ROWNUM AS stg_row_no, e.* FROM ext_stop_times e;

-- Step 5: proof: rows in each raw file vs rows in staging (DIFFERENCE must be 0)
SET PAGESIZE 100 LINESIZE 120
COLUMN raw_file FORMAT A20
SELECT raw_file, expected_rows, staged_rows, staged_rows - expected_rows AS difference
FROM (
  SELECT 'agency.txt' AS raw_file, 3 AS expected_rows, (SELECT COUNT(*) FROM stg_agency) AS staged_rows FROM dual
  UNION ALL
  SELECT 'routes.txt' AS raw_file, 55 AS expected_rows, (SELECT COUNT(*) FROM stg_routes) AS staged_rows FROM dual
  UNION ALL
  SELECT 'fare_attributes.txt' AS raw_file, 49 AS expected_rows, (SELECT COUNT(*) FROM stg_fare_attributes) AS staged_rows FROM dual
  UNION ALL
  SELECT 'fare_rules.txt' AS raw_file, 62 AS expected_rows, (SELECT COUNT(*) FROM stg_fare_rules) AS staged_rows FROM dual
  UNION ALL
  SELECT 'calendar.txt' AS raw_file, 2 AS expected_rows, (SELECT COUNT(*) FROM stg_calendar) AS staged_rows FROM dual
  UNION ALL
  SELECT 'trips.txt' AS raw_file, 220 AS expected_rows, (SELECT COUNT(*) FROM stg_trips) AS staged_rows FROM dual
  UNION ALL
  SELECT 'frequencies.txt' AS raw_file, 220 AS expected_rows, (SELECT COUNT(*) FROM stg_frequencies) AS staged_rows FROM dual
  UNION ALL
  SELECT 'stops.txt' AS raw_file, 2607 AS expected_rows, (SELECT COUNT(*) FROM stg_stops) AS staged_rows FROM dual
  UNION ALL
  SELECT 'stop_times.txt' AS raw_file, 2608 AS expected_rows, (SELECT COUNT(*) FROM stg_stop_times) AS staged_rows FROM dual
);

-- Step 6: proof that the 14 long route descriptions with a line break
-- were kept in one row (expect 14)
SELECT COUNT(*) AS descriptions_with_line_break
FROM   stg_routes
WHERE  INSTR(route_desc, CHR(10)) > 0;

-- Step 7: a few sample rows of route 101 exactly as staged (all text)
COLUMN route_id        FORMAT A8
COLUMN agency_id       FORMAT A9
COLUMN route_long_name FORMAT A22
COLUMN route_desc      FORMAT A45
SELECT stg_row_no, route_id, agency_id, route_long_name, route_desc
FROM   stg_routes WHERE route_id IN ('101','102','109');

COLUMN stop_id   FORMAT A11
COLUMN stop_name FORMAT A20
COLUMN stop_lat  FORMAT A20
COLUMN stop_lon  FORMAT A20
SELECT * FROM stg_stops WHERE stg_row_no <= 5;
