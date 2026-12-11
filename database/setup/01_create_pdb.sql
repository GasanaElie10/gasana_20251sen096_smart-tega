-- =============================================================================
-- Script     : 01_create_pdb.sql
-- Project    : Smart-Tega - Bus Overcrowding and Peak-Demand Monitor
-- Student    : NDAMUKUNDA Gasana Elie
-- Student ID : 20251SEN096
-- Group      : C
-- Course     : INSY 8311 Database Development with PL/SQL
-- Phase      : III - Database (PDB) Creation, Task 1
-- Purpose    : Create, open and save the state of the project pluggable database
-- Run as     : SYS AS SYSDBA, connected to the CDB root (service name FREE)
-- Database   : Oracle AI Database 26ai Free (release 23.26)
-- =============================================================================
-- PDB name rule: GroupName_StudentID_FirstName_ProjectName_DB, lowercase,
-- starts with a letter, 30 characters or fewer.
--   c _ 20251sen096 _ gasana _ stega _ db  =  29 characters
--   ("smarttega" would make 33 characters, so the project name is shortened to "stega")
-- =============================================================================

-- 1. Check where we are: a PDB can only be created from the CDB root.
--    Expected result: CON_NAME = CDB$ROOT
SHOW CON_NAME;

-- 2. List the PDBs that exist before we start (PDB$SEED and FREEPDB1).
SELECT con_id, name, open_mode
FROM   v$pdbs
ORDER  BY con_id;

-- 3. Create the PDB as a copy of the seed (PDB$SEED, the empty template).
--    ADMIN USER : Oracle requires a first local administrator when a PDB is
--                 created from the seed. The project admin (gasana_admin) is
--                 created separately in 02_create_user.sql (Task 2).
--    FILE_NAME_CONVERT : copy the seed files from the pdbseed folder into a
--                 new folder named after the PDB, so its files stay separate.
CREATE PLUGGABLE DATABASE c_20251sen096_gasana_stega_db
  ADMIN USER stega_pdbadmin IDENTIFIED BY gasana
  FILE_NAME_CONVERT = (
    'C:\app\GASANA\product\26ai\oradata\FREE\pdbseed\',
    'C:\app\GASANA\product\26ai\oradata\FREE\c_20251sen096_gasana_stega_db\'
  );

-- 4. A new PDB starts in MOUNTED mode (closed). Open it for reading and writing.
ALTER PLUGGABLE DATABASE c_20251sen096_gasana_stega_db OPEN;

-- 5. Save the state: Oracle remembers that this PDB is OPEN and opens it
--    automatically every time the database restarts.
ALTER PLUGGABLE DATABASE c_20251sen096_gasana_stega_db SAVE STATE;

-- 6. Verify (screenshot this result):
--    the PDB exists and its open mode is READ WRITE.
SELECT con_id, name, open_mode, TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS checked_at
FROM   v$pdbs
WHERE  name = UPPER('c_20251sen096_gasana_stega_db');

-- 7. Verify the saved state: one row with STATE = OPEN means it will reopen
--    automatically after a restart.
SELECT con_name, state
FROM   dba_pdb_saved_states
WHERE  con_name = UPPER('c_20251sen096_gasana_stega_db');

-- 8. Show where the new PDB's data files were created.
SELECT f.file_name
FROM   cdb_data_files f
JOIN   v$pdbs p ON p.con_id = f.con_id
WHERE  p.name = UPPER('c_20251sen096_gasana_stega_db');
