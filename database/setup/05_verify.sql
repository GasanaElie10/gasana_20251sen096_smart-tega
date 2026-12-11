-- =============================================================================
-- Script     : 05_verify.sql
-- Project    : Smart-Tega - Bus Overcrowding and Peak-Demand Monitor
-- Student    : NDAMUKUNDA Gasana Elie
-- Student ID : 20251SEN096
-- Group      : C
-- Course     : INSY 8311 Database Development with PL/SQL
-- Phase      : III - Database (PDB) Creation, Task 5 (port) and Task 6 (verify)
-- Purpose    : Set the HTTPS port of the PDB and prove the whole Phase III setup
-- Run as     : gasana_admin (connection to service c_20251sen096_gasana_stega_db)
-- =============================================================================
-- Note on Task 5: EM Express was removed from Oracle 23ai/26ai, so the page
-- https://localhost:5596/em does not open on this installation. The port is
-- still configured as required, and the monitoring screenshots are taken from
-- SQL Developer's DBA panel instead, as the phase instructions allow.
-- =============================================================================

SET LINESIZE 120
SET PAGESIZE 100
COLUMN who             FORMAT A14
COLUMN con_name        FORMAT A32
COLUMN name            FORMAT A32
COLUMN open_mode       FORMAT A10
COLUMN username        FORMAT A14
COLUMN account_status  FORMAT A8
COLUMN default_ts      FORMAT A16
COLUMN temp_ts         FORMAT A16
COLUMN tablespace_name FORMAT A16
COLUMN contents        FORMAT A10
COLUMN autoext         FORMAT A7
COLUMN log_mode        FORMAT A12
COLUMN checked_at      FORMAT A19

-- 0. Who and where: expected GASANA_ADMIN in C_20251SEN096_GASANA_STEGA_DB
SELECT USER AS who,
       SYS_CONTEXT('USERENV', 'CON_NAME')        AS con_name,
       TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS checked_at
FROM   dual;

-- ----------------------------------------------------------------------------
-- TASK 5 - HTTPS port for the PDB: 55 + last two digits of 20251SEN096 = 5596
-- ----------------------------------------------------------------------------

-- 1. Set the HTTPS port of this PDB (DBMS_XDB_CONFIG is Oracle's built-in
--    web listener configuration; gasana_admin may use it through the DBA role).
EXEC DBMS_XDB_CONFIG.SETHTTPSPORT(5596);

-- 2. Read it back. Expected: 5596
SELECT DBMS_XDB_CONFIG.GETHTTPSPORT AS https_port FROM dual;

-- ----------------------------------------------------------------------------
-- TASK 6 - verification
-- ----------------------------------------------------------------------------

-- 3. The PDB exists and is open. Expected: READ WRITE
SELECT con_id, name, open_mode
FROM   v$pdbs;

-- 4. The admin user's default and temporary tablespaces.
--    Expected: SMARTTEGA_DATA and SMARTTEGA_TEMP
SELECT username,
       account_status,
       default_tablespace   AS default_ts,
       temporary_tablespace AS temp_ts
FROM   dba_users
WHERE  username = 'GASANA_ADMIN';

-- 5. Each tablespace with its size, autoextend setting and maximum size.
--    Expected: DATA 100 / YES / 10 / 1024, IDX 50 / YES / 10 / 500,
--              TEMP 50 / YES / 10 / 500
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

-- 6. The archive log mode of the database (a CDB setting, visible from the PDB).
--    Expected: ARCHIVELOG
SELECT name AS cdb_name, log_mode
FROM   v$database;
