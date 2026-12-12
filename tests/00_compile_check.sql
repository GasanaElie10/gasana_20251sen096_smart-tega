-- =============================================================================
-- Name     : NDAMUKUNDA Gasana Elie
-- Student  : 20251SEN096 | Group C
-- Project  : Smart-Tega: Bus Overcrowding and Peak-Demand Monitor
-- Phase V  | Test 00: compile proof (design answer 7)
-- Expected : 8 objects, all VALID, 0 rows in USER_ERRORS
-- Run as   : GASANA_ADMIN in c_20251sen096_gasana_stega_db
-- =============================================================================
SELECT USER AS username,
       SYS_CONTEXT('USERENV','CON_NAME') AS pdb_name,
       TO_CHAR(SYSDATE,'YYYY-MM-DD HH24:MI:SS') AS run_at
FROM   dual;

COLUMN object_name FORMAT A22
SELECT object_name, object_type, status,
       TO_CHAR(last_ddl_time, 'YYYY-MM-DD HH24:MI') AS compiled_at
FROM   user_objects
WHERE  object_type IN ('PACKAGE', 'PACKAGE BODY', 'FUNCTION', 'PROCEDURE')
ORDER  BY object_type, object_name;

SELECT o.objects, o.valid_objects, e.compile_errors,
       CASE WHEN o.objects = 8 AND o.valid_objects = 8 AND e.compile_errors = 0
            THEN 'PASS' ELSE 'FAIL' END AS result
FROM  (SELECT COUNT(*)                                          AS objects,
              SUM(CASE WHEN status = 'VALID' THEN 1 ELSE 0 END) AS valid_objects
       FROM   user_objects
       WHERE  object_type IN ('PACKAGE', 'PACKAGE BODY', 'FUNCTION', 'PROCEDURE')) o,
      (SELECT COUNT(*) AS compile_errors FROM user_errors) e;
