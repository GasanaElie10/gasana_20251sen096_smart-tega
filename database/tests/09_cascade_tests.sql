-- =============================================================================
-- Smart-Tega | Phase IV | Task 4: prove the three delete rules
--   ON DELETE CASCADE   trip -> trip_stop, trip_frequency
--   ON DELETE SET NULL  fare -> route
--   NO ACTION           agency -> route
-- Run as: GASANA_ADMIN in c_20251sen096_gasana_stega_db (after 07)
-- Everything is undone with ROLLBACK at the end, so the data stays the same.
-- =============================================================================
WHENEVER SQLERROR CONTINUE

SELECT USER AS username,
       SYS_CONTEXT('USERENV','CON_NAME') AS pdb_name,
       TO_CHAR(SYSDATE,'YYYY-MM-DD HH24:MI:SS') AS run_at
FROM   dual;

-- -----------------------------------------------------------------------------
-- TEST 1  ON DELETE CASCADE: delete trip 22907888 (route 101)
--         its 13 trip_stop rows and its frequency row must disappear with it
-- -----------------------------------------------------------------------------
SELECT 'BEFORE' AS moment,
       (SELECT COUNT(*) FROM trip           WHERE trip_id = 22907888) AS trip_rows,
       (SELECT COUNT(*) FROM trip_stop      WHERE trip_id = 22907888) AS trip_stop_rows,
       (SELECT COUNT(*) FROM trip_frequency WHERE trip_id = 22907888) AS frequency_rows
FROM   dual;

DELETE FROM trip WHERE trip_id = 22907888;

SELECT 'AFTER' AS moment,
       (SELECT COUNT(*) FROM trip           WHERE trip_id = 22907888) AS trip_rows,
       (SELECT COUNT(*) FROM trip_stop      WHERE trip_id = 22907888) AS trip_stop_rows,
       (SELECT COUNT(*) FROM trip_frequency WHERE trip_id = 22907888) AS frequency_rows
FROM   dual;

-- -----------------------------------------------------------------------------
-- TEST 2  ON DELETE SET NULL: delete the fare used by route 101
--         route 101 must stay, with an empty fare_id
-- -----------------------------------------------------------------------------
SELECT 'BEFORE' AS moment, route_id, long_name, fare_id
FROM   route WHERE route_id = 101;

DELETE FROM fare WHERE fare_id = (SELECT fare_id FROM route WHERE route_id = 101);

SELECT 'AFTER' AS moment, route_id, long_name, fare_id
FROM   route WHERE route_id = 101;

-- -----------------------------------------------------------------------------
-- TEST 3  NO ACTION: delete agency KBS while it still has routes
-- expected: ORA-02292 integrity constraint (GASANA_ADMIN.FK_ROUTE_AGENCY) violated - child record found
-- -----------------------------------------------------------------------------
SELECT agency_id, agency_name,
       (SELECT COUNT(*) FROM route r WHERE r.agency_id = a.agency_id) AS routes_of_agency
FROM   agency a WHERE agency_name = 'KBS';

DELETE FROM agency WHERE agency_name = 'KBS';

-- -----------------------------------------------------------------------------
-- Undo everything and show the data is back
-- -----------------------------------------------------------------------------
ROLLBACK;

SELECT 'RESTORED' AS moment,
       (SELECT COUNT(*) FROM trip_stop WHERE trip_id = 22907888) AS trip_stop_rows,
       (SELECT fare_id FROM route WHERE route_id = 101)          AS route_101_fare_id,
       (SELECT COUNT(*) FROM agency WHERE agency_name = 'KBS')   AS kbs_rows
FROM   dual;
