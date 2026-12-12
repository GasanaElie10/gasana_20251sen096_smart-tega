-- =============================================================================
-- Smart-Tega | Phase IV | Task 3: prove the constraints work
-- Run as: GASANA_ADMIN in c_20251sen096_gasana_stega_db (after 07)
-- Each test below is an insert that MUST be rejected. The Oracle error is the proof.
-- The DEFAULT test inserts one row, shows the default value, then rolls back.
-- Nothing in this script changes the data: it ends with ROLLBACK.
-- =============================================================================
WHENEVER SQLERROR CONTINUE

SELECT USER AS username,
       SYS_CONTEXT('USERENV','CON_NAME') AS pdb_name,
       TO_CHAR(SYSDATE,'YYYY-MM-DD HH24:MI:SS') AS run_at
FROM   dual;

-- TEST 1  PRIMARY KEY: agency 1 (KBS) already exists
-- expected: ORA-00001 unique constraint (GASANA_ADMIN.PK_AGENCY) violated
INSERT INTO agency (agency_id, agency_name) VALUES (1, 'Test Agency');

-- TEST 2  FOREIGN KEY: agency 99 does not exist
-- expected: ORA-02291 integrity constraint (GASANA_ADMIN.FK_ROUTE_AGENCY) violated - parent key not found
INSERT INTO route (route_id, agency_id, long_name) VALUES (999, 99, 'Test route');

-- TEST 3  NOT NULL: a stop must have a latitude
-- expected: ORA-01400 cannot insert NULL into ("GASANA_ADMIN"."STOP"."LATITUDE")
INSERT INTO stop (stop_name, latitude, longitude) VALUES ('Test stop', NULL, 30.06);

-- TEST 4  UNIQUE: the agency name KBS is already used
-- expected: ORA-00001 unique constraint (GASANA_ADMIN.UQ_AGENCY_AGENCY_NAME) violated
INSERT INTO agency (agency_id, agency_name) VALUES (9, 'KBS');

-- TEST 5  CHECK: a fare price must be greater than 0
-- expected: ORA-02290 check constraint (GASANA_ADMIN.CK_FARE_PRICE) violated
INSERT INTO fare (fare_id, price, currency) VALUES (999, -200, 'RWF');

-- TEST 6  CHECK: a stop must be inside Kigali (latitude -2.10 to -1.80)
-- expected: ORA-02290 check constraint (GASANA_ADMIN.CK_STOP_LATITUDE) violated
INSERT INTO stop (stop_name, latitude, longitude) VALUES ('Test stop', 5.00, 30.06);

-- TEST 7  DEFAULT: insert a fare without a currency -> Oracle fills in 'RWF'
INSERT INTO fare (fare_id, price) VALUES (998, 300);
SELECT fare_id, price, currency AS currency_filled_by_default
FROM   fare
WHERE  fare_id = 998;

ROLLBACK;

-- After the tests: no test row was kept
SELECT (SELECT COUNT(*) FROM fare  WHERE fare_id IN (998, 999))   AS test_fares_left,
       (SELECT COUNT(*) FROM route WHERE route_id = 999)          AS test_routes_left,
       (SELECT COUNT(*) FROM stop  WHERE stop_name = 'Test stop') AS test_stops_left
FROM   dual;
