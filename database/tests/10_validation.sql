-- =============================================================================
-- Smart-Tega | Phase IV | Task 10: validate the loaded data
--   1. row counts: raw file -> staging -> table, with the reason for every difference
--   2. no child row without its parent (all 12 foreign keys)
--   3. all constraints still ENABLED and VALIDATED
-- Joins, GROUP BY and subqueries are in queries/phase4_test_queries.sql
-- Run as: GASANA_ADMIN in c_20251sen096_gasana_stega_db (after 07)
-- =============================================================================
SELECT USER AS username,
       SYS_CONTEXT('USERENV','CON_NAME') AS pdb_name,
       TO_CHAR(SYSDATE,'YYYY-MM-DD HH24:MI:SS') AS run_at
FROM   dual;

-- 1. Row counts and why they differ ------------------------------------------
COLUMN target_table FORMAT A16
COLUMN reason       FORMAT A58
SELECT 'AGENCY' AS target_table, 3 AS raw_rows,
       (SELECT COUNT(*) FROM stg_agency) AS staging_rows,
       (SELECT COUNT(*) FROM agency) AS table_rows,
       'same' AS reason FROM dual
UNION ALL SELECT 'FARE', 49, (SELECT COUNT(*) FROM stg_fare_attributes), (SELECT COUNT(*) FROM fare),
       'same' FROM dual
UNION ALL SELECT 'ROUTE (fare)', 62, (SELECT COUNT(*) FROM stg_fare_rules),
       (SELECT COUNT(*) FROM route WHERE fare_id IS NOT NULL),
       '9 fare rules pointed to routes that do not exist (06 step 5)' FROM dual
UNION ALL SELECT 'ROUTE', 55, (SELECT COUNT(*) FROM stg_routes), (SELECT COUNT(*) FROM route),
       'same; 2 routes have no fare rule, fare_id is empty' FROM dual
UNION ALL SELECT 'SERVICE_CALENDAR', 2, (SELECT COUNT(*) FROM stg_calendar), (SELECT COUNT(*) FROM service_calendar),
       'same' FROM dual
UNION ALL SELECT 'TRIP', 220, (SELECT COUNT(*) FROM stg_trips), (SELECT COUNT(*) FROM trip),
       'same' FROM dual
UNION ALL SELECT 'TRIP_FREQUENCY', 220, (SELECT COUNT(*) FROM stg_frequencies), (SELECT COUNT(*) FROM trip_frequency),
       'same' FROM dual
UNION ALL SELECT 'STOP', 2607, (SELECT COUNT(*) FROM stg_stops), (SELECT COUNT(*) FROM stop),
       '529 raw copies at the same GPS point merged (06 step 8)' FROM dual
UNION ALL SELECT 'TRIP_STOP', 2608, (SELECT COUNT(*) FROM stg_stop_times), (SELECT COUNT(*) FROM trip_stop),
       'same; raw stop id kept in gtfs_stop_id' FROM dual;

-- 2. Orphan check: every child row has its parent (all must be 0) -------------
COLUMN foreign_key FORMAT A34
SELECT 'fk_route_agency' AS foreign_key, COUNT(*) AS orphan_rows
FROM   route c WHERE NOT EXISTS (SELECT 1 FROM agency p WHERE p.agency_id = c.agency_id)
UNION ALL SELECT 'fk_route_fare', COUNT(*)
FROM   route c WHERE c.fare_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM fare p WHERE p.fare_id = c.fare_id)
UNION ALL SELECT 'fk_trip_route', COUNT(*)
FROM   trip c WHERE NOT EXISTS (SELECT 1 FROM route p WHERE p.route_id = c.route_id)
UNION ALL SELECT 'fk_trip_service_calendar', COUNT(*)
FROM   trip c WHERE NOT EXISTS (SELECT 1 FROM service_calendar p WHERE p.service_id = c.service_id)
UNION ALL SELECT 'fk_trip_frequency_trip', COUNT(*)
FROM   trip_frequency c WHERE NOT EXISTS (SELECT 1 FROM trip p WHERE p.trip_id = c.trip_id)
UNION ALL SELECT 'fk_trip_stop_trip', COUNT(*)
FROM   trip_stop c WHERE NOT EXISTS (SELECT 1 FROM trip p WHERE p.trip_id = c.trip_id)
UNION ALL SELECT 'fk_trip_stop_stop', COUNT(*)
FROM   trip_stop c WHERE NOT EXISTS (SELECT 1 FROM stop p WHERE p.stop_id = c.stop_id)
UNION ALL SELECT 'fk_count_trip_trip', COUNT(*)
FROM   count_trip c WHERE NOT EXISTS (SELECT 1 FROM trip p WHERE p.trip_id = c.trip_id)
UNION ALL SELECT 'fk_count_trip_bus_type', COUNT(*)
FROM   count_trip c WHERE NOT EXISTS (SELECT 1 FROM bus_type p WHERE p.bus_type_id = c.bus_type_id)
UNION ALL SELECT 'fk_passenger_count_count_trip', COUNT(*)
FROM   passenger_count c WHERE NOT EXISTS (SELECT 1 FROM count_trip p WHERE p.count_trip_id = c.count_trip_id)
UNION ALL SELECT 'fk_passenger_count_stop', COUNT(*)
FROM   passenger_count c WHERE NOT EXISTS (SELECT 1 FROM stop p WHERE p.stop_id = c.stop_id)
UNION ALL SELECT 'fk_overload_alert_passenger_count', COUNT(*)
FROM   overload_alert c WHERE NOT EXISTS (SELECT 1 FROM passenger_count p
                                          WHERE p.count_trip_id = c.count_trip_id
                                          AND   p.stop_sequence = c.stop_sequence);

-- 3. Constraint status after the load ------------------------------------------
SELECT constraint_type, COUNT(*) AS total,
       SUM(CASE WHEN status = 'ENABLED' AND validated = 'VALIDATED' THEN 1 ELSE 0 END) AS enabled_validated
FROM   user_constraints
WHERE  table_name IN ('AGENCY','FARE','ROUTE','SERVICE_CALENDAR','TRIP','TRIP_FREQUENCY',
                      'STOP','TRIP_STOP','BUS_TYPE','COUNT_TRIP','PASSENGER_COUNT',
                      'OVERLOAD_ALERT','AUDIT_LOG')
GROUP  BY constraint_type
ORDER  BY constraint_type;

SELECT COUNT(*) AS not_enabled_or_not_validated
FROM   user_constraints
WHERE  table_name IN ('AGENCY','FARE','ROUTE','SERVICE_CALENDAR','TRIP','TRIP_FREQUENCY',
                      'STOP','TRIP_STOP','BUS_TYPE','COUNT_TRIP','PASSENGER_COUNT',
                      'OVERLOAD_ALERT','AUDIT_LOG')
AND    (status <> 'ENABLED' OR validated <> 'VALIDATED');
