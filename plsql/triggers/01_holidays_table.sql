-- =============================================================================
-- Name     : NDAMUKUNDA Gasana Elie
-- Student  : 20251SEN096 | Group C
-- Project  : Smart-Tega: Bus Overcrowding and Peak-Demand Monitor
-- Phase VI | Script 01: HOLIDAYS table (Task 1)
-- Purpose  : Stores Rwanda's public holidays. The rule
--            "no INSERT/UPDATE/DELETE on weekdays or public holidays of the
--            upcoming month" reads its holiday dates from here, never from code.
--            The audit log table (AUDIT_LOG) already exists since Phase IV:
--            user, date and time, table, operation, result ALLOWED/DENIED.
-- Source   : Rwanda public holidays (fixed dates + Easter 2027).
--            Eid al-Fitr and Eid al-Adha are added when the date is announced.
-- Run as   : GASANA_ADMIN in c_20251sen096_gasana_stega_db
-- =============================================================================
SELECT USER AS username,
       SYS_CONTEXT('USERENV','CON_NAME') AS pdb_name,
       TO_CHAR(SYSDATE,'YYYY-MM-DD HH24:MI:SS') AS run_at
FROM   dual;

CREATE TABLE holidays (
  holiday_date  DATE         CONSTRAINT pk_holidays PRIMARY KEY
                             USING INDEX TABLESPACE smarttega_idx,
  holiday_name  VARCHAR2(60) CONSTRAINT nn_holidays_holiday_name NOT NULL,
  added_by      VARCHAR2(128) DEFAULT USER
                             CONSTRAINT nn_holidays_added_by NOT NULL,
  added_at      DATE         DEFAULT SYSDATE
                             CONSTRAINT nn_holidays_added_at NOT NULL,
  -- a holiday is a whole day: no hours or minutes stored
  CONSTRAINT ck_holidays_whole_day CHECK (holiday_date = TRUNC(holiday_date))
) TABLESPACE smarttega_data;

-- Rwanda public holidays: rest of 2026 and 2027
INSERT INTO holidays (holiday_date, holiday_name) VALUES (DATE '2026-12-25', 'Christmas Day');
INSERT INTO holidays (holiday_date, holiday_name) VALUES (DATE '2026-12-26', 'Boxing Day');
INSERT INTO holidays (holiday_date, holiday_name) VALUES (DATE '2027-01-01', 'New Year''s Day');
INSERT INTO holidays (holiday_date, holiday_name) VALUES (DATE '2027-01-02', 'Day after New Year');
INSERT INTO holidays (holiday_date, holiday_name) VALUES (DATE '2027-02-01', 'National Heroes'' Day');
INSERT INTO holidays (holiday_date, holiday_name) VALUES (DATE '2027-03-26', 'Good Friday');
INSERT INTO holidays (holiday_date, holiday_name) VALUES (DATE '2027-03-29', 'Easter Monday');
INSERT INTO holidays (holiday_date, holiday_name) VALUES (DATE '2027-04-07', 'Genocide against the Tutsi Memorial Day');
INSERT INTO holidays (holiday_date, holiday_name) VALUES (DATE '2027-05-01', 'Labour Day');
INSERT INTO holidays (holiday_date, holiday_name) VALUES (DATE '2027-07-01', 'Independence Day');
INSERT INTO holidays (holiday_date, holiday_name) VALUES (DATE '2027-07-04', 'Liberation Day');
INSERT INTO holidays (holiday_date, holiday_name) VALUES (DATE '2027-08-06', 'Umuganura Day');
INSERT INTO holidays (holiday_date, holiday_name) VALUES (DATE '2027-08-15', 'Assumption Day');
INSERT INTO holidays (holiday_date, holiday_name) VALUES (DATE '2027-12-25', 'Christmas Day');
INSERT INTO holidays (holiday_date, holiday_name) VALUES (DATE '2027-12-26', 'Boxing Day');
COMMIT;

-- Proof: the table and the holidays of this month and the upcoming month
COLUMN holiday_name FORMAT A40
SELECT TO_CHAR(holiday_date, 'YYYY-MM-DD DY', 'NLS_DATE_LANGUAGE=ENGLISH') AS holiday_date,
       holiday_name
FROM   holidays
WHERE  holiday_date BETWEEN TRUNC(SYSDATE, 'MM')
                        AND LAST_DAY(ADD_MONTHS(TRUNC(SYSDATE), 1))
ORDER  BY holidays.holiday_date;

SELECT COUNT(*) AS holidays_stored FROM holidays;
