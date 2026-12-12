-- =====================================================================
-- Name       : NDAMUKUNDA Gasana Elie
-- Student ID : 20251SEN096
-- Group      : C
-- Project    : Smart-Tega: Bus Overcrowding and Peak-Demand Monitor
-- Phase      : IV - Task 8: clean the staged data
-- PDB        : c_20251sen096_gasana_stega_db
-- Run as     : GASANA_ADMIN (F5), after 05_staging_load.sql
-- ---------------------------------------------------------------------
-- Every step changes the STAGING tables only (the raw files are never
-- touched) and writes how many rows it changed into STG_CLEANING_LOG.
--   1. Trim spaces                       (all 9 staging tables)
--   2. Remove line breaks                 (route descriptions)
--   3. "Unknown" stop names -> empty      (stops)
--   4. Merge spelling variants            (stop names)
--   5. Remove orphan fare rules           (fare rules -> missing route)
--   6. Remove duplicate rows              (all 9 staging tables)
--   7. Type check: can every value be converted to NUMBER / DATE / time?
--   8. Merge stop copies into real places (map raw stop id -> place)
-- To run it again from scratch: run 05_staging_load.sql first.
-- =====================================================================

SET SERVEROUTPUT ON
-- numbers in the files use "." as decimal point
ALTER SESSION SET NLS_NUMERIC_CHARACTERS = '.,';

SELECT USER AS username,
       SYS_CONTEXT('USERENV','CON_NAME') AS pdb_name,
       TO_CHAR(SYSDATE,'YYYY-MM-DD HH24:MI:SS') AS run_at
FROM   dual;

-- ---------------------------------------------------------------------
-- 0. Helper tables (dropped first so the script can be re-run)
-- ---------------------------------------------------------------------
BEGIN
  FOR t IN (SELECT table_name FROM user_tables
            WHERE table_name IN ('STG_CLEANING_LOG','STG_NAME_FIX',
                                 'STG_STOP_PLACE','STG_STOP_MAP')) LOOP
    EXECUTE IMMEDIATE 'DROP TABLE ' || t.table_name || ' PURGE';
  END LOOP;
END;
/

-- the cleaning log: one row per step and table
CREATE TABLE stg_cleaning_log (
  step_no       NUMBER(2),
  step_name     VARCHAR2(60),
  table_name    VARCHAR2(30),
  rows_changed  NUMBER,
  logged_at     DATE DEFAULT SYSDATE
) TABLESPACE smarttega_data;

-- ---------------------------------------------------------------------
-- 1. TRIM: remove spaces before and after every text value.
--    One UPDATE per table; it only touches rows where a value changes.
-- ---------------------------------------------------------------------
DECLARE
  v_rows  NUMBER;
  v_set   VARCHAR2(4000);
  v_where VARCHAR2(4000);
BEGIN
  FOR t IN (SELECT table_name FROM user_tables
            WHERE table_name IN ('STG_AGENCY','STG_ROUTES','STG_FARE_ATTRIBUTES',
                                 'STG_FARE_RULES','STG_CALENDAR','STG_TRIPS',
                                 'STG_FREQUENCIES','STG_STOPS','STG_STOP_TIMES')
            ORDER BY table_name) LOOP
    SELECT LISTAGG(column_name || ' = TRIM(' || column_name || ')', ', ')
             WITHIN GROUP (ORDER BY column_id),
           LISTAGG(column_name || ' <> TRIM(' || column_name || ')', ' OR ')
             WITHIN GROUP (ORDER BY column_id)
    INTO   v_set, v_where
    FROM   user_tab_columns
    WHERE  table_name = t.table_name AND data_type = 'VARCHAR2';

    EXECUTE IMMEDIATE 'UPDATE ' || t.table_name || ' SET ' || v_set ||
                      ' WHERE ' || v_where;
    v_rows := SQL%ROWCOUNT;   -- rows changed by the statement above
    INSERT INTO stg_cleaning_log (step_no, step_name, table_name, rows_changed)
    VALUES (1, 'Trim spaces', t.table_name, v_rows);
  END LOOP;
  COMMIT;
END;
/

-- ---------------------------------------------------------------------
-- 2. LINE BREAKS: 14 route descriptions contain a line break inside
--    the text; replace it (and the spaces around it) with one space.
-- ---------------------------------------------------------------------
DECLARE
  v_rows NUMBER;
BEGIN
  UPDATE stg_routes
  SET    route_desc = REGEXP_REPLACE(route_desc, '\s*' || CHR(10) || '\s*', ' ')
  WHERE  INSTR(route_desc, CHR(10)) > 0;
  v_rows := SQL%ROWCOUNT;   -- rows changed by the statement above
  INSERT INTO stg_cleaning_log (step_no, step_name, table_name, rows_changed)
  VALUES (2, 'Remove line breaks in route_desc', 'STG_ROUTES', v_rows);
  COMMIT;
END;
/

-- ---------------------------------------------------------------------
-- 3. "Unknown" is not a name: set it to empty (NULL) until the survey
--    gives the real name.
-- ---------------------------------------------------------------------
DECLARE
  v_rows NUMBER;
BEGIN
  UPDATE stg_stops
  SET    stop_name = NULL
  WHERE  LOWER(stop_name) = 'unknown';
  v_rows := SQL%ROWCOUNT;   -- rows changed by the statement above
  INSERT INTO stg_cleaning_log (step_no, step_name, table_name, rows_changed)
  VALUES (3, 'Unknown stop name -> NULL', 'STG_STOPS', v_rows);
  COMMIT;
END;
/

-- ---------------------------------------------------------------------
-- 4. SPELLING VARIANTS: names that differ only by capitals, spaces,
--    punctuation or a final "s" are the same name, e.g.
--    "sonatube", "Sonatubes", "SONATUBES" -> one spelling.
--    match key  = lower case, letters and digits only, final "s" removed
--    kept name  = the spelling used most often for that key
--    STG_NAME_FIX keeps every change (old -> new) as evidence.
-- ---------------------------------------------------------------------
CREATE TABLE stg_name_fix TABLESPACE smarttega_data AS
WITH named AS (
  SELECT stop_name,
         REGEXP_REPLACE(REGEXP_REPLACE(LOWER(stop_name), '[^a-z0-9]', ''), 's$', '') AS match_key
  FROM   stg_stops
  WHERE  stop_name IS NOT NULL
),
spellings AS (
  SELECT match_key, stop_name, COUNT(*) AS times_used
  FROM   named
  GROUP  BY match_key, stop_name
),
best AS (
  SELECT match_key,
         MAX(stop_name) KEEP (DENSE_RANK FIRST ORDER BY times_used DESC, stop_name) AS kept_name
  FROM   spellings
  GROUP  BY match_key
)
SELECT s.match_key, s.stop_name AS old_name, b.kept_name AS new_name, s.times_used
FROM   spellings s
JOIN   best b ON b.match_key = s.match_key
WHERE  s.stop_name <> b.kept_name;

DECLARE
  v_rows NUMBER;
BEGIN
  UPDATE stg_stops s
  SET    s.stop_name = (SELECT f.new_name FROM stg_name_fix f WHERE f.old_name = s.stop_name)
  WHERE  s.stop_name IN (SELECT old_name FROM stg_name_fix);
  v_rows := SQL%ROWCOUNT;   -- rows changed by the statement above
  INSERT INTO stg_cleaning_log (step_no, step_name, table_name, rows_changed)
  VALUES (4, 'Merge spelling variants of stop names', 'STG_STOPS', v_rows);
  COMMIT;
END;
/

-- ---------------------------------------------------------------------
-- 5. ORPHANS: fare rules that point to a route that does not exist
--    (they would break the foreign key ROUTE -> FARE).
-- ---------------------------------------------------------------------
DECLARE
  v_rows NUMBER;
BEGIN
  DELETE FROM stg_fare_rules fr
  WHERE  NOT EXISTS (SELECT 1 FROM stg_routes r WHERE r.route_id = fr.route_id);
  v_rows := SQL%ROWCOUNT;   -- rows changed by the statement above
  INSERT INTO stg_cleaning_log (step_no, step_name, table_name, rows_changed)
  VALUES (5, 'Delete fare rules of missing routes', 'STG_FARE_RULES', v_rows);
  COMMIT;
END;
/

-- ---------------------------------------------------------------------
-- 6. DUPLICATES: delete a row when an identical row (all columns except
--    stg_row_no) appears earlier in the same file.
-- ---------------------------------------------------------------------
DECLARE
  v_rows NUMBER;
  v_cols VARCHAR2(4000);
BEGIN
  FOR t IN (SELECT table_name FROM user_tables
            WHERE table_name IN ('STG_AGENCY','STG_ROUTES','STG_FARE_ATTRIBUTES',
                                 'STG_FARE_RULES','STG_CALENDAR','STG_TRIPS',
                                 'STG_FREQUENCIES','STG_STOPS','STG_STOP_TIMES')
            ORDER BY table_name) LOOP
    SELECT LISTAGG(column_name, ', ') WITHIN GROUP (ORDER BY column_id)
    INTO   v_cols
    FROM   user_tab_columns
    WHERE  table_name = t.table_name AND column_name <> 'STG_ROW_NO';

    EXECUTE IMMEDIATE
      'DELETE FROM ' || t.table_name || ' WHERE ROWID IN (' ||
      ' SELECT rid FROM (SELECT ROWID AS rid, ROW_NUMBER() OVER (PARTITION BY ' ||
      v_cols || ' ORDER BY stg_row_no) AS rn FROM ' || t.table_name || ') WHERE rn > 1)';
    v_rows := SQL%ROWCOUNT;   -- rows changed by the statement above
    INSERT INTO stg_cleaning_log (step_no, step_name, table_name, rows_changed)
    VALUES (6, 'Delete duplicate rows', t.table_name, v_rows);
  END LOOP;
  COMMIT;
END;
/

-- ---------------------------------------------------------------------
-- 7. TYPE CHECK: count the values that could NOT be converted to the
--    target type. The conversion itself is done in 07_load_tables.sql.
--    Expect 0 everywhere. rows_changed here = number of bad values.
-- ---------------------------------------------------------------------
INSERT INTO stg_cleaning_log (step_no, step_name, table_name, rows_changed)
SELECT 7, 'Type check: bad numbers', 'ALL STAGING',
       (SELECT COUNT(*) FROM stg_agency          WHERE VALIDATE_CONVERSION(agency_id AS NUMBER) = 0)
     + (SELECT COUNT(*) FROM stg_routes          WHERE VALIDATE_CONVERSION(route_id AS NUMBER) = 0
                                                    OR VALIDATE_CONVERSION(agency_id AS NUMBER) = 0)
     + (SELECT COUNT(*) FROM stg_fare_attributes WHERE VALIDATE_CONVERSION(fare_id AS NUMBER) = 0
                                                    OR VALIDATE_CONVERSION(price AS NUMBER) = 0)
     + (SELECT COUNT(*) FROM stg_fare_rules      WHERE VALIDATE_CONVERSION(fare_id AS NUMBER) = 0
                                                    OR VALIDATE_CONVERSION(route_id AS NUMBER) = 0)
     + (SELECT COUNT(*) FROM stg_calendar        WHERE VALIDATE_CONVERSION(service_id AS NUMBER) = 0
                                                    OR VALIDATE_CONVERSION(monday AS NUMBER) = 0
                                                    OR VALIDATE_CONVERSION(sunday AS NUMBER) = 0)
     + (SELECT COUNT(*) FROM stg_trips           WHERE VALIDATE_CONVERSION(trip_id AS NUMBER) = 0
                                                    OR VALIDATE_CONVERSION(route_id AS NUMBER) = 0
                                                    OR VALIDATE_CONVERSION(direction_id AS NUMBER) = 0)
     + (SELECT COUNT(*) FROM stg_frequencies     WHERE VALIDATE_CONVERSION(headway_secs AS NUMBER) = 0)
     + (SELECT COUNT(*) FROM stg_stops           WHERE VALIDATE_CONVERSION(stop_id AS NUMBER) = 0
                                                    OR VALIDATE_CONVERSION(stop_lat AS NUMBER) = 0
                                                    OR VALIDATE_CONVERSION(stop_lon AS NUMBER) = 0)
     + (SELECT COUNT(*) FROM stg_stop_times      WHERE VALIDATE_CONVERSION(stop_id AS NUMBER) = 0
                                                    OR VALIDATE_CONVERSION(stop_sequence AS NUMBER) = 0)
FROM dual;

INSERT INTO stg_cleaning_log (step_no, step_name, table_name, rows_changed)
SELECT 7, 'Type check: bad dates (YYYYMMDD)', 'STG_CALENDAR',
       COUNT(*)
FROM   stg_calendar
WHERE  VALIDATE_CONVERSION(start_date AS DATE, 'YYYYMMDD') = 0
   OR  VALIDATE_CONVERSION(end_date   AS DATE, 'YYYYMMDD') = 0;

INSERT INTO stg_cleaning_log (step_no, step_name, table_name, rows_changed)
SELECT 7, 'Type check: bad times (HH:MI:SS)', 'FREQUENCIES + STOP_TIMES',
       (SELECT COUNT(*) FROM stg_frequencies
        WHERE NOT REGEXP_LIKE(start_time, '^[0-2][0-9]:[0-5][0-9]:[0-5][0-9]$')
           OR NOT REGEXP_LIKE(end_time,   '^[0-2][0-9]:[0-5][0-9]:[0-5][0-9]$'))
     + (SELECT COUNT(*) FROM stg_stop_times
        WHERE NOT REGEXP_LIKE(arrival_time,   '^[0-2][0-9]:[0-5][0-9]:[0-5][0-9]$')
           OR NOT REGEXP_LIKE(departure_time, '^[0-2][0-9]:[0-5][0-9]:[0-5][0-9]$'))
FROM dual;
COMMIT;

-- ---------------------------------------------------------------------
-- 8. MERGE STOP COPIES: the raw file has one copy of a stop per trip.
--    Copies whose GPS is the same when rounded to 4 decimals (about 11 m)
--    are one real place.
--    STG_STOP_PLACE = one row per real place (becomes table STOP)
--      name = the name used most often by its copies (NULL if none)
--      GPS  = exact GPS of its lowest raw stop id (so it stays unique)
--    STG_STOP_MAP   = raw stop id -> place (used to load TRIP_STOP)
-- ---------------------------------------------------------------------
CREATE TABLE stg_stop_map TABLESPACE smarttega_data AS
SELECT TO_NUMBER(stop_id) AS gtfs_stop_id,
       ROUND(TO_NUMBER(stop_lat), 4) || ',' || ROUND(TO_NUMBER(stop_lon), 4) AS place_key,
       CAST(NULL AS NUMBER) AS place_no
FROM   stg_stops;

CREATE TABLE stg_stop_place TABLESPACE smarttega_data AS
SELECT DENSE_RANK() OVER (ORDER BY MIN(TO_NUMBER(s.stop_id))) AS place_no,
       m.place_key,
       STATS_MODE(s.stop_name) AS stop_name,
       MAX(TO_NUMBER(s.stop_lat)) KEEP (DENSE_RANK FIRST ORDER BY TO_NUMBER(s.stop_id)) AS latitude,
       MAX(TO_NUMBER(s.stop_lon)) KEEP (DENSE_RANK FIRST ORDER BY TO_NUMBER(s.stop_id)) AS longitude,
       COUNT(*) AS raw_copies
FROM   stg_stops s
JOIN   stg_stop_map m ON m.gtfs_stop_id = TO_NUMBER(s.stop_id)
GROUP  BY m.place_key;

UPDATE stg_stop_map m
SET    m.place_no = (SELECT p.place_no FROM stg_stop_place p WHERE p.place_key = m.place_key);

INSERT INTO stg_cleaning_log (step_no, step_name, table_name, rows_changed)
SELECT 8, 'Raw stop copies merged into real places', 'STG_STOP_PLACE',
       (SELECT COUNT(*) FROM stg_stops) - (SELECT COUNT(*) FROM stg_stop_place)
FROM dual;
COMMIT;

-- =====================================================================
-- PROOF
-- =====================================================================
SET PAGESIZE 100 LINESIZE 140
COLUMN step_name  FORMAT A42
COLUMN table_name FORMAT A24

-- A. The cleaning log: how many rows each step changed (Task 8)
SELECT step_no, step_name, table_name, rows_changed
FROM   stg_cleaning_log
ORDER  BY step_no, table_name;

-- B. Examples of merged spellings (old -> new)
COLUMN old_name FORMAT A28
COLUMN new_name FORMAT A28
SELECT old_name, new_name, times_used
FROM   stg_name_fix
ORDER  BY times_used DESC, old_name
FETCH FIRST 12 ROWS ONLY;

-- C. Result of the stop merge
SELECT (SELECT COUNT(*) FROM stg_stops)                              AS raw_stops,
       (SELECT COUNT(*) FROM stg_stop_place)                         AS real_places,
       (SELECT COUNT(*) FROM stg_stop_place WHERE stop_name IS NULL) AS places_without_name,
       (SELECT COUNT(*) FROM stg_stop_map   WHERE place_no IS NULL)  AS unmapped_raw_stops
FROM dual;

-- D. Example: the places named like "sonatube(s)"
COLUMN stop_name FORMAT A20
SELECT place_no, stop_name, latitude, longitude, raw_copies
FROM   stg_stop_place
WHERE  LOWER(stop_name) LIKE 'sonatube%'
ORDER  BY place_no;
