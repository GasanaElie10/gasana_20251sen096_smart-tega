-- =============================================================================
-- Smart-Tega | Phase IV | Task 9 (part 2): load MY route 101 passenger counts
-- Source : data/survey/route101_counts.csv  (typed from the paper counting sheets)
-- Fills  : BUS_TYPE, COUNT_TRIP, PASSENGER_COUNT
--          (+ fills empty STOP names with the real name I wrote on the sheet)
-- OVERLOAD_ALERT is filled later by the trigger (Phase V/VI), not here.
-- Run as : GASANA_ADMIN in c_20251sen096_gasana_stega_db (after 07_load_tables.sql)
--
-- BEFORE RUNNING: copy the CSV into Oracle's load folder (Oracle cannot read
-- inside C:\Users\GASANA, see 05_staging_load.sql). In PowerShell:
--   New-Item -ItemType Directory -Force C:\app\GASANA\product\26ai\smarttega_load\survey
--   Copy-Item "<project>\data\survey\route101_counts.csv" C:\app\GASANA\product\26ai\smarttega_load\survey\
--
-- The script can be run again: it removes the old survey rows first.
-- =============================================================================
SET SERVEROUTPUT ON

SELECT USER AS username,
       SYS_CONTEXT('USERENV','CON_NAME') AS pdb_name,
       TO_CHAR(SYSDATE,'YYYY-MM-DD HH24:MI:SS') AS run_at
FROM   dual;

CREATE OR REPLACE DIRECTORY survey_dir AS 'C:\app\GASANA\product\26ai\smarttega_load\survey';

-- 1. Staging: read the CSV as text (no row can be rejected) ------------------
BEGIN
  FOR t IN (SELECT table_name FROM user_tables
            WHERE  table_name IN ('EXT_SURVEY','STG_SURVEY')) LOOP
    EXECUTE IMMEDIATE 'DROP TABLE ' || t.table_name || ' PURGE';
  END LOOP;
END;
/

CREATE TABLE ext_survey (
  sheet_no          VARCHAR2(4000),
  survey_date       VARCHAR2(4000),
  trip_start_time   VARCHAR2(4000),
  route_id          VARCHAR2(4000),
  direction_id      VARCHAR2(4000),
  bus_type          VARCHAR2(4000),
  capacity_seated   VARCHAR2(4000),
  capacity_standing VARCHAR2(4000),
  start_load        VARCHAR2(4000),
  weather           VARCHAR2(4000),
  stop_sequence     VARCHAR2(4000),
  gtfs_stop_id      VARCHAR2(4000),
  gtfs_stop_name    VARCHAR2(4000),
  real_stop_name    VARCHAR2(4000),
  time_left         VARCHAR2(4000),
  boardings         VARCHAR2(4000),
  alightings        VARCHAR2(4000),
  notes             VARCHAR2(4000)
)
ORGANIZATION EXTERNAL (
  TYPE ORACLE_LOADER
  DEFAULT DIRECTORY survey_dir
  ACCESS PARAMETERS (
    RECORDS DELIMITED BY NEWLINE
    CHARACTERSET AL32UTF8
    SKIP 1
    NOBADFILE NOLOGFILE NODISCARDFILE
    FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
    LRTRIM
    MISSING FIELD VALUES ARE NULL
    ( sheet_no CHAR(4000), survey_date CHAR(4000), trip_start_time CHAR(4000),
      route_id CHAR(4000), direction_id CHAR(4000), bus_type CHAR(4000),
      capacity_seated CHAR(4000), capacity_standing CHAR(4000), start_load CHAR(4000),
      weather CHAR(4000), stop_sequence CHAR(4000), gtfs_stop_id CHAR(4000),
      gtfs_stop_name CHAR(4000), real_stop_name CHAR(4000), time_left CHAR(4000),
      boardings CHAR(4000), alightings CHAR(4000), notes CHAR(4000) )
  )
  LOCATION ('route101_counts.csv')
)
REJECT LIMIT UNLIMITED;

-- clean while copying: trim, remove Windows line ends, lower-case the weather,
-- and skip empty lines
CREATE TABLE stg_survey TABLESPACE smarttega_data AS
SELECT ROWNUM AS stg_row_no,
       TRIM(sheet_no) AS sheet_no, TRIM(survey_date) AS survey_date,
       TRIM(trip_start_time) AS trip_start_time, TRIM(route_id) AS route_id,
       TRIM(direction_id) AS direction_id, TRIM(bus_type) AS bus_type,
       TRIM(capacity_seated) AS capacity_seated, TRIM(capacity_standing) AS capacity_standing,
       TRIM(start_load) AS start_load, LOWER(TRIM(weather)) AS weather,
       TRIM(stop_sequence) AS stop_sequence, TRIM(gtfs_stop_id) AS gtfs_stop_id,
       TRIM(gtfs_stop_name) AS gtfs_stop_name, TRIM(real_stop_name) AS real_stop_name,
       TRIM(time_left) AS time_left, TRIM(boardings) AS boardings,
       TRIM(alightings) AS alightings, TRIM(REPLACE(notes, CHR(13))) AS notes
FROM   ext_survey
WHERE  TRIM(sheet_no) IS NOT NULL;

-- 2. Remove old survey rows (children first) ----------------------------------
BEGIN
  DELETE FROM overload_alert;
  DELETE FROM passenger_count;
  DELETE FROM count_trip;
  DELETE FROM bus_type;
  COMMIT;
END;
/

-- 3. BUS_TYPE: one row per bus type written on the sheets ---------------------
INSERT INTO bus_type (type_name, seated_capacity, standing_capacity)
SELECT bus_type, MAX(TO_NUMBER(capacity_seated)), MAX(TO_NUMBER(capacity_standing))
FROM   stg_survey
GROUP  BY bus_type;

-- 4. COUNT_TRIP: one row per counting sheet -----------------------------------
--    trip_id = the GTFS trip of route 101 in that direction whose
--    frequency window covers my start time (else the first trip of that direction)
INSERT INTO count_trip (trip_id, bus_type_id, sheet_no, count_date,
                        start_time, start_load, weather)
SELECT NVL(
         (SELECT MIN(t.trip_id)
          FROM   trip t JOIN trip_frequency f ON f.trip_id = t.trip_id
          WHERE  t.route_id     = TO_NUMBER(s.route_id)
          AND    t.direction_id = TO_NUMBER(s.direction_id)
          AND    TO_DSINTERVAL('0 ' || SUBSTR(s.trip_start_time, 1, 5) || ':00')
                 BETWEEN f.start_time AND f.end_time),
         (SELECT MIN(t.trip_id) FROM trip t
          WHERE  t.route_id     = TO_NUMBER(s.route_id)
          AND    t.direction_id = TO_NUMBER(s.direction_id))),
       b.bus_type_id,
       TO_NUMBER(s.sheet_no),
       TO_DATE(s.survey_date, 'YYYY-MM-DD'),
       TO_DSINTERVAL('0 ' || SUBSTR(s.trip_start_time, 1, 5) || ':00'),
       TO_NUMBER(s.start_load),
       s.weather
FROM  (SELECT DISTINCT sheet_no, survey_date, trip_start_time, route_id,
                       direction_id, bus_type, start_load, weather
       FROM   stg_survey) s
JOIN   bus_type b ON b.type_name = s.bus_type;

-- 5. PASSENGER_COUNT: one row per stop per sheet ------------------------------
--    the GTFS stop id on the sheet is turned into the real place (stg_stop_map)
INSERT INTO passenger_count (count_trip_id, stop_sequence, stop_id, time_left,
                             boardings, alightings, notes)
SELECT c.count_trip_id,
       TO_NUMBER(s.stop_sequence),
       m.place_no,
       CASE WHEN s.time_left IS NOT NULL
            THEN TO_DSINTERVAL('0 ' || SUBSTR(s.time_left, 1, 5) || ':00') END,
       NVL(TO_NUMBER(s.boardings), 0),
       NVL(TO_NUMBER(s.alightings), 0),
       s.notes
FROM   stg_survey   s
JOIN   count_trip   c ON c.sheet_no      = TO_NUMBER(s.sheet_no)
JOIN   stg_stop_map m ON m.gtfs_stop_id = s.gtfs_stop_id;

-- 6. Give a name to "Unknown" stops when I wrote the real name ----------------
UPDATE stop st
SET    st.stop_name = (SELECT MAX(s.real_stop_name)
                       FROM   stg_survey s
                       JOIN   stg_stop_map m ON m.gtfs_stop_id = s.gtfs_stop_id
                       WHERE  m.place_no = st.stop_id
                       AND    s.real_stop_name IS NOT NULL)
WHERE  st.stop_name IS NULL
AND    EXISTS (SELECT 1
               FROM   stg_survey s
               JOIN   stg_stop_map m ON m.gtfs_stop_id = s.gtfs_stop_id
               WHERE  m.place_no = st.stop_id
               AND    s.real_stop_name IS NOT NULL);

COMMIT;

-- =============================================================================
-- PROOF 1: CSV rows -> table rows (difference must be 0)
-- =============================================================================
SELECT (SELECT COUNT(*) FROM stg_survey)                      AS csv_stop_rows,
       (SELECT COUNT(*) FROM passenger_count)                 AS passenger_count_rows,
       (SELECT COUNT(DISTINCT sheet_no) FROM stg_survey)      AS sheets,
       (SELECT COUNT(*) FROM count_trip)                      AS count_trip_rows,
       (SELECT COUNT(*) FROM bus_type)                        AS bus_types
FROM   dual;

-- PROOF 2: passengers on board after each stop, and the overcrowded stops
COLUMN stop_name FORMAT A20
SELECT sheet_no, stop_sequence, stop_name, boardings, alightings,
       load_after_stop, capacity, occupancy_pct,
       CASE WHEN load_after_stop > capacity THEN 'OVERLOADED' END AS flag
FROM   vw_stop_load
ORDER  BY sheet_no, stop_sequence;
