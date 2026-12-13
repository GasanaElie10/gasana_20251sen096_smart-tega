-- =============================================================================
-- Name     : NDAMUKUNDA Gasana Elie
-- Student  : 20251SEN096 | Group C
-- Project  : Smart-Tega: Bus Overcrowding and Peak-Demand Monitor
-- Phase VI | Security 02: who can do what (access control, Task 6)
-- Approach : least privilege, through roles
--   GASANA_ADMIN        owner of all tables and code (the only DBA)
--   SMARTTEGA_VIEWER    role SMARTTEGA_VIEWER_ROLE:
--                        SELECT on the 5 reporting views + stop search
--                        -> managers and the dashboard: read only
--   SMARTTEGA_CLERK     role SMARTTEGA_CLERK_ROLE:
--                        everything the viewer has + EXECUTE on the
--                        procedures that record counts
--                        -> data entry, but ONLY through my procedures,
--                           so every check, trigger and audit row applies
--   Nobody else gets:   INSERT/UPDATE/DELETE on any table, the GTFS tables,
--                        pkg_rule_clock (the test date) or pkg_audit.
-- Note     : the two demo accounts have simple passwords for the class
--            demonstration only; in real use they would follow a password
--            policy and expire on first login.
-- Run as   : GASANA_ADMIN in c_20251sen096_gasana_stega_db (has DBA)
-- Re-run   : safe, it drops and re-creates the users and roles
-- =============================================================================
SELECT USER AS username,
       SYS_CONTEXT('USERENV','CON_NAME') AS pdb_name
FROM   dual;

-- clean start (ignore "does not exist" the first time)
BEGIN
  FOR x IN (SELECT 'DROP USER ' || username || ' CASCADE' AS cmd
            FROM   all_users
            WHERE  username IN ('SMARTTEGA_CLERK', 'SMARTTEGA_VIEWER')
            UNION ALL
            SELECT 'DROP ROLE ' || role
            FROM   dba_roles
            WHERE  role IN ('SMARTTEGA_CLERK_ROLE', 'SMARTTEGA_VIEWER_ROLE')) LOOP
    EXECUTE IMMEDIATE x.cmd;
  END LOOP;
END;
/

-- ---------------------------------------------------------------- roles
CREATE ROLE smarttega_viewer_role;
GRANT SELECT ON vw_route_stops          TO smarttega_viewer_role;
GRANT SELECT ON vw_route_summary        TO smarttega_viewer_role;
GRANT SELECT ON vw_stop_load            TO smarttega_viewer_role;
GRANT SELECT ON vw_route_hour_load      TO smarttega_viewer_role;
GRANT SELECT ON vw_open_overload_alerts TO smarttega_viewer_role;
GRANT EXECUTE ON prc_search_stops       TO smarttega_viewer_role;

CREATE ROLE smarttega_clerk_role;
GRANT smarttega_viewer_role             TO smarttega_clerk_role;
GRANT EXECUTE ON prc_start_count_trip   TO smarttega_clerk_role;
GRANT EXECUTE ON prc_record_count       TO smarttega_clerk_role;
GRANT EXECUTE ON pkg_smart_tega         TO smarttega_clerk_role;

-- ---------------------------------------------------------------- users
-- Passwords are typed when the script runs (never stored in this file).
SET VERIFY OFF
ACCEPT viewer_pwd CHAR PROMPT 'Password for SMARTTEGA_VIEWER: ' HIDE
ACCEPT clerk_pwd  CHAR PROMPT 'Password for SMARTTEGA_CLERK: ' HIDE
CREATE USER smarttega_viewer IDENTIFIED BY "&viewer_pwd"
  DEFAULT TABLESPACE smarttega_data QUOTA 0 ON smarttega_data;
GRANT CREATE SESSION        TO smarttega_viewer;
GRANT smarttega_viewer_role TO smarttega_viewer;

CREATE USER smarttega_clerk IDENTIFIED BY "&clerk_pwd"
  DEFAULT TABLESPACE smarttega_data QUOTA 0 ON smarttega_data;
GRANT CREATE SESSION        TO smarttega_clerk;
GRANT smarttega_clerk_role  TO smarttega_clerk;

-- ---------------------------------------------------------------- proof
COLUMN grantee    FORMAT A22
COLUMN table_name FORMAT A26
COLUMN privilege  FORMAT A10
SELECT grantee, table_name, privilege
FROM   user_tab_privs_made
ORDER  BY grantee, privilege, table_name;

COLUMN granted_role FORMAT A24
SELECT grantee, granted_role
FROM   dba_role_privs
WHERE  grantee IN ('SMARTTEGA_CLERK', 'SMARTTEGA_VIEWER', 'SMARTTEGA_CLERK_ROLE')
ORDER  BY grantee;
