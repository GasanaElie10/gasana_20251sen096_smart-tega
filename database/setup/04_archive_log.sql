-- =============================================================================
-- Script     : 04_archive_log.sql
-- Project    : Smart-Tega - Bus Overcrowding and Peak-Demand Monitor
-- Student    : NDAMUKUNDA Gasana Elie
-- Student ID : 20251SEN096
-- Group      : C
-- Course     : INSY 8311 Database Development with PL/SQL
-- Phase      : III - Database (PDB) Creation, Task 4
-- Purpose    : Show the archive log mode and enable ARCHIVELOG mode
-- Run as     : SYS AS SYSDBA in SQL*Plus (terminal), connected to the CDB root:
--                sqlplus / as sysdba
--                @04_archive_log.sql
--              Not in VS Code: SHUTDOWN closes every connection and VS Code
--              cannot run STARTUP.
-- WARNING    : LOCAL LAPTOP ONLY. Never run Part B on the shared lab server.
-- =============================================================================
-- Why archive logging cannot be enabled for a single PDB:
--   All PDBs in a container share ONE set of redo log files, owned by the CDB.
--   Archive logging means copying those shared redo logs before they are reused,
--   so it cannot be switched on for one PDB and off for another.
--   It is therefore a CDB-level setting: it needs SYSDBA in the CDB root and a
--   restart (mount) of the whole CDB, which affects every PDB at once.
-- =============================================================================

SET ECHO ON
SET LINESIZE 120
SET PAGESIZE 100
COLUMN name        FORMAT A32
COLUMN open_mode   FORMAT A12
COLUMN log_mode    FORMAT A14
COLUMN value       FORMAT A60
COLUMN archived_file FORMAT A70

-- ----------------------------------------------------------------------------
-- PART A - show the current mode (safe anywhere)
-- ----------------------------------------------------------------------------

-- 1. Must be CDB$ROOT: the archive mode belongs to the container.
SHOW CON_NAME

-- 2. Current archive log mode (expected before: NOARCHIVELOG).
SELECT name, log_mode, TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS checked_at
FROM   v$database;

-- 3. SQL*Plus summary of the archive settings.
ARCHIVE LOG LIST

-- ----------------------------------------------------------------------------
-- PART B - enable ARCHIVELOG (local laptop only)
-- Before running: create the folder  C:\app\GASANA\product\26ai\archivelog
-- ----------------------------------------------------------------------------

-- 4. Choose where the archived copies of the redo logs are written.
--    SCOPE=SPFILE: saved in the server parameter file, used from the next startup.
ALTER SYSTEM SET log_archive_dest_1 = 'LOCATION=C:\app\GASANA\product\26ai\archivelog' SCOPE = SPFILE;

-- 5. Stop the WHOLE database (CDB and all its PDBs) cleanly.
SHUTDOWN IMMEDIATE

-- 6. Start the instance and mount the database without opening it.
--    The archive mode can only be changed in the MOUNT state.
STARTUP MOUNT

-- 7. Turn archive logging on for the whole CDB.
ALTER DATABASE ARCHIVELOG;

-- 8. Open the database again. Our PDB opens by itself because its state
--    was saved in 01_create_pdb.sql (SAVE STATE).
ALTER DATABASE OPEN;

-- ----------------------------------------------------------------------------
-- PART C - verify (screenshot this part)
-- ----------------------------------------------------------------------------

-- 9. Expected now: ARCHIVELOG
SELECT name, log_mode, TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS checked_at
FROM   v$database;

ARCHIVE LOG LIST

-- 10. Force Oracle to archive the current redo log now. ARCHIVE LOG CURRENT
--     waits until the copy is finished (SWITCH LOGFILE does not wait, so the
--     next query could run before the file exists).
ALTER SYSTEM ARCHIVE LOG CURRENT;

-- 11. Show the archived file that was just created in the archive folder.
SELECT name AS archived_file, TO_CHAR(completion_time, 'YYYY-MM-DD HH24:MI:SS') AS completed
FROM   v$archived_log
WHERE  name IS NOT NULL
ORDER  BY completion_time DESC
FETCH FIRST 3 ROWS ONLY;

-- 12. Our PDB is back and open after the restart (expected READ WRITE).
SELECT con_id, name, open_mode
FROM   v$pdbs
ORDER  BY con_id;
