-- =============================================================================
-- Name     : NDAMUKUNDA Gasana Elie
-- Student  : 20251SEN096 | Group C
-- Project  : Smart-Tega: Bus Overcrowding and Peak-Demand Monitor
-- Phase VI | Script 05: simple triggers (Task 3)
-- Purpose  : One BEFORE INSERT OR UPDATE OR DELETE statement-level trigger per
--            protected table. Each one only applies the weekday/holiday rule:
--            pkg_audit.check_rule logs the attempt (ALLOWED or DENIED) and
--            stops a forbidden change with a clear message.
--            Statement level = one check and one audit row per statement,
--            even when the statement changes many rows.
--            PASSENGER_COUNT has a COMPOUND trigger instead (script 06),
--            because it must also do work after the statement.
-- Run as   : GASANA_ADMIN in c_20251sen096_gasana_stega_db
-- =============================================================================
CREATE OR REPLACE TRIGGER trg_bus_type_rule
  BEFORE INSERT OR UPDATE OR DELETE ON bus_type
BEGIN
  pkg_audit.check_rule('BUS_TYPE',
    CASE WHEN INSERTING THEN 'INSERT' WHEN UPDATING THEN 'UPDATE' ELSE 'DELETE' END);
END trg_bus_type_rule;
/
SHOW ERRORS TRIGGER trg_bus_type_rule

CREATE OR REPLACE TRIGGER trg_count_trip_rule
  BEFORE INSERT OR UPDATE OR DELETE ON count_trip
BEGIN
  pkg_audit.check_rule('COUNT_TRIP',
    CASE WHEN INSERTING THEN 'INSERT' WHEN UPDATING THEN 'UPDATE' ELSE 'DELETE' END);
END trg_count_trip_rule;
/
SHOW ERRORS TRIGGER trg_count_trip_rule

CREATE OR REPLACE TRIGGER trg_overload_alert_rule
  BEFORE INSERT OR UPDATE OR DELETE ON overload_alert
BEGIN
  pkg_audit.check_rule('OVERLOAD_ALERT',
    CASE WHEN INSERTING THEN 'INSERT' WHEN UPDATING THEN 'UPDATE' ELSE 'DELETE' END);
END trg_overload_alert_rule;
/
SHOW ERRORS TRIGGER trg_overload_alert_rule

CREATE OR REPLACE TRIGGER trg_holidays_rule
  BEFORE INSERT OR UPDATE OR DELETE ON holidays
BEGIN
  pkg_audit.check_rule('HOLIDAYS',
    CASE WHEN INSERTING THEN 'INSERT' WHEN UPDATING THEN 'UPDATE' ELSE 'DELETE' END);
END trg_holidays_rule;
/
SHOW ERRORS TRIGGER trg_holidays_rule
