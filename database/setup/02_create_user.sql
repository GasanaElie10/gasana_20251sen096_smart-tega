-- =============================================================================
-- Script     : 02_create_user.sql
-- Project    : Smart-Tega - Bus Overcrowding and Peak-Demand Monitor
-- Student    : NDAMUKUNDA Gasana Elie
-- Student ID : 20251SEN096
-- Group      : C
-- Course     : INSY 8311 Database Development with PL/SQL
-- Phase      : III - Database (PDB) Creation, Task 2
-- Purpose    : Create the PDB admin user gasana_admin with the DBA role
-- Run as     : PART A as SYS AS SYSDBA (connection to service FREE)
--              PART B as gasana_admin (connection to service c_20251sen096_gasana_stega_db)
-- =============================================================================
-- Lab convention from the phase instructions: username = firstname_admin,
-- password = first name. Never use such a weak password on a real system.
-- Default and temporary tablespaces are set in 03_tablespaces.sql (Task 3),
-- because the project tablespaces do not exist yet.
-- =============================================================================

SET LINESIZE 120
COLUMN con_name       FORMAT A32
COLUMN username       FORMAT A16
COLUMN account_status FORMAT A16
COLUMN granted_role   FORMAT A12
COLUMN privilege      FORMAT A16

-- ----------------------------------------------------------------------------
-- PART A - run as SYS AS SYSDBA
-- ----------------------------------------------------------------------------

-- 1. Move from the CDB root into the project PDB, so the user is created
--    INSIDE the PDB (a local user that exists only in this PDB).
ALTER SESSION SET CONTAINER = c_20251sen096_gasana_stega_db;

-- 2. Check: expected C_20251SEN096_GASANA_STEGA_DB
SHOW CON_NAME;

-- 3. Create the admin user (password = first name, lab rule).
CREATE USER gasana_admin IDENTIFIED BY gasana;

-- 4. Give the DBA role inside this PDB (full administration of the PDB only,
--    no power in the CDB root or in other PDBs).
GRANT DBA TO gasana_admin;

-- 5. Allow the user to log in. DBA already includes it; granted explicitly
--    so the right to connect is clear.
GRANT CREATE SESSION TO gasana_admin;

-- 6. Verify the user and its role (screenshot this result).
SELECT SYS_CONTEXT('USERENV', 'CON_NAME') AS con_name,
       u.username,
       u.account_status,
       r.granted_role,
       TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS checked_at
FROM   dba_users u
JOIN   dba_role_privs r ON r.grantee = u.username
WHERE  u.username = 'GASANA_ADMIN';

-- ----------------------------------------------------------------------------
-- PART B - run as gasana_admin
-- New connection: user gasana_admin / password gasana / role Default /
-- host localhost / port 1521 / Service Name c_20251sen096_gasana_stega_db
-- Select only the query below and run it (Ctrl+Enter), then screenshot it.
-- ----------------------------------------------------------------------------

-- 7. Confirm the connection: who am I, and in which PDB?
SELECT USER                                      AS username,
       SYS_CONTEXT('USERENV', 'CON_NAME')        AS con_name,
       SYS_CONTEXT('USERENV', 'SERVICE_NAME')    AS service_name,
       TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS connected_at
FROM   dual;
