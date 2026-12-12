-- =============================================================================
-- Name     : NDAMUKUNDA Gasana Elie
-- Student  : 20251SEN096 | Group C
-- Project  : Smart-Tega: Bus Overcrowding and Peak-Demand Monitor
-- Phase VI | Audit log queries
-- Purpose  : Questions a manager or auditor asks about who changed what.
-- Run as   : GASANA_ADMIN in c_20251sen096_gasana_stega_db
-- =============================================================================
SELECT USER AS username,
       SYS_CONTEXT('USERENV','CON_NAME') AS pdb_name
FROM   dual;

COLUMN username   FORMAT A16
COLUMN table_name FORMAT A16
COLUMN details    FORMAT A90

-- Q1. The last 20 attempts, newest first
SELECT audit_id,
       TO_CHAR(action_time, 'YYYY-MM-DD HH24:MI:SS') AS real_time,
       username, table_name, action, status, details
FROM   audit_log
ORDER  BY audit_id DESC
FETCH FIRST 20 ROWS ONLY;

-- Q2. How many attempts were allowed and denied, per table and operation
SELECT table_name, action,
       SUM(CASE WHEN status = 'ALLOWED' THEN 1 ELSE 0 END) AS allowed,
       SUM(CASE WHEN status = 'DENIED'  THEN 1 ELSE 0 END) AS denied,
       COUNT(*)                                            AS total
FROM   audit_log
GROUP  BY table_name, action
ORDER  BY table_name, action;

-- Q3. Every DENIED attempt, with the reason
SELECT TO_CHAR(action_time, 'YYYY-MM-DD HH24:MI:SS') AS real_time,
       username, table_name, action, details
FROM   audit_log
WHERE  status = 'DENIED'
ORDER  BY action_time;

-- Q4. Activity per user
SELECT username,
       COUNT(*)                                            AS attempts,
       SUM(CASE WHEN status = 'DENIED' THEN 1 ELSE 0 END)  AS denied,
       TO_CHAR(MIN(action_time), 'YYYY-MM-DD HH24:MI')     AS first_attempt,
       TO_CHAR(MAX(action_time), 'YYYY-MM-DD HH24:MI')     AS last_attempt
FROM   audit_log
GROUP  BY username
ORDER  BY attempts DESC;

-- Q5. Attempts made with a test date (kept visible on purpose)
SELECT COUNT(*) AS test_date_attempts,
       SUM(CASE WHEN status = 'DENIED' THEN 1 ELSE 0 END) AS denied
FROM   audit_log
WHERE  details LIKE '%[TEST DATE%';

-- Q6. Attempts per day of the week (real time): should show no ALLOWED
--     changes on Monday to Friday, except rows made with a test date
SELECT TO_CHAR(action_time, 'DY', 'NLS_DATE_LANGUAGE=ENGLISH') AS real_day,
       status,
       COUNT(*) AS attempts
FROM   audit_log
GROUP  BY TO_CHAR(action_time, 'DY', 'NLS_DATE_LANGUAGE=ENGLISH'), status
ORDER  BY 1, 2;
