-- =============================================================================
-- Script     : 03_tablespaces.sql
-- Project    : Smart-Tega - Bus Overcrowding and Peak-Demand Monitor
-- Student    : NDAMUKUNDA Gasana Elie
-- Student ID : 20251SEN096
-- Group      : C
-- Course     : INSY 8311 Database Development with PL/SQL
-- Phase      : III - Database (PDB) Creation, Task 3
-- Purpose    : Create the data, index and temporary tablespaces and make them
--              the defaults of gasana_admin
-- Run as     : gasana_admin (connection to service c_20251sen096_gasana_stega_db)
-- =============================================================================
-- A tablespace is a named storage area made of one or more files on disk.
--   smarttega_data : tables          100M, grows by 10M, max 1G
--   smarttega_idx  : indexes          50M, grows by 10M, max 500M
--   smarttega_temp : temporary work   50M, grows by 10M, max 500M (sorting, joins)
-- Separating tables, indexes and temporary work keeps them easy to monitor and
-- manage. MAXSIZE stops any of them from filling the whole disk.
-- =============================================================================

SET LINESIZE 120
COLUMN who             FORMAT A14
COLUMN con_name        FORMAT A32
COLUMN tablespace_name FORMAT A16
COLUMN contents        FORMAT A10
COLUMN autoext         FORMAT A7
COLUMN username        FORMAT A14
COLUMN default_ts      FORMAT A16
COLUMN temp_ts         FORMAT A16
COLUMN quota           FORMAT A10

-- 1. Check who and where we are.
--    Expected: GASANA_ADMIN inside C_20251SEN096_GASANA_STEGA_DB
SELECT USER AS who, SYS_CONTEXT('USERENV', 'CON_NAME') AS con_name FROM dual;

-- 2. Tablespace for TABLES (permanent data).
--    DATAFILE    : the file on disk, placed in the PDB's own folder
--    SIZE 100M   : starting size
--    AUTOEXTEND ON NEXT 10M : when full, grow by 10 MB at a time
--    MAXSIZE 1G  : never grow beyond 1 GB
CREATE TABLESPACE smarttega_data
  DATAFILE 'C:\app\GASANA\product\26ai\oradata\FREE\c_20251sen096_gasana_stega_db\SMARTTEGA_DATA01.DBF'
  SIZE 100M AUTOEXTEND ON NEXT 10M MAXSIZE 1G;

-- 3. Tablespace for INDEXES (kept apart from the tables).
CREATE TABLESPACE smarttega_idx
  DATAFILE 'C:\app\GASANA\product\26ai\oradata\FREE\c_20251sen096_gasana_stega_db\SMARTTEGA_IDX01.DBF'
  SIZE 50M AUTOEXTEND ON NEXT 10M MAXSIZE 500M;

-- 4. TEMPORARY tablespace: used by Oracle for sorting (ORDER BY, GROUP BY)
--    and big joins. It holds no permanent data, so it uses a TEMPFILE,
--    not a DATAFILE.
CREATE TEMPORARY TABLESPACE smarttega_temp
  TEMPFILE 'C:\app\GASANA\product\26ai\oradata\FREE\c_20251sen096_gasana_stega_db\SMARTTEGA_TEMP01.DBF'
  SIZE 50M AUTOEXTEND ON NEXT 10M MAXSIZE 500M;

-- 5. Make them the defaults of gasana_admin:
--    DEFAULT TABLESPACE   : new tables go to smarttega_data automatically
--    TEMPORARY TABLESPACE : sorting work goes to smarttega_temp
--    QUOTA UNLIMITED      : the user may use all the space in data and idx
--                           (the space is still limited by MAXSIZE)
ALTER USER gasana_admin
  DEFAULT TABLESPACE smarttega_data
  TEMPORARY TABLESPACE smarttega_temp
  QUOTA UNLIMITED ON smarttega_data
  QUOTA UNLIMITED ON smarttega_idx;

-- 6. Verify the three tablespaces (screenshot this result).
--    size_mb = current size, next_mb = growth step, max_mb = upper limit
SELECT t.tablespace_name,
       t.contents,
       ROUND(f.bytes / 1024 / 1024)                       AS size_mb,
       f.autoextensible                                   AS autoext,
       ROUND(f.increment_by * t.block_size / 1024 / 1024) AS next_mb,
       ROUND(f.maxbytes / 1024 / 1024)                    AS max_mb
FROM  (SELECT tablespace_name, bytes, autoextensible, increment_by, maxbytes FROM dba_data_files
       UNION ALL
       SELECT tablespace_name, bytes, autoextensible, increment_by, maxbytes FROM dba_temp_files) f
JOIN   dba_tablespaces t ON t.tablespace_name = f.tablespace_name
WHERE  t.tablespace_name LIKE 'SMARTTEGA%'
ORDER  BY t.tablespace_name;

-- 7. Verify the user's defaults and quotas (screenshot this result).
--    quota UNLIMITED means max_bytes = -1 in DBA_TS_QUOTAS.
SELECT u.username,
       u.default_tablespace   AS default_ts,
       u.temporary_tablespace AS temp_ts,
       q.tablespace_name,
       CASE q.max_bytes WHEN -1 THEN 'UNLIMITED'
            ELSE TO_CHAR(ROUND(q.max_bytes / 1024 / 1024)) || 'M' END AS quota,
       TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS checked_at
FROM   dba_users u
JOIN   dba_ts_quotas q ON q.username = u.username
WHERE  u.username = 'GASANA_ADMIN'
ORDER  BY q.tablespace_name;
