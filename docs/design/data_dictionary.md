# Data Dictionary (physical)

Phase IV, Task 2 + Task 4 · Smart-Tega: Bus Overcrowding and Peak-Demand Monitor
NDAMUKUNDA Gasana Elie · 20251SEN096 · Group C · PDB `c_20251sen096_gasana_stega_db`

This extends the Phase II logical dictionary with Oracle data types, sizes, named constraints and delete rules.
All tables are stored in tablespace `SMARTTEGA_DATA`; all indexes in `SMARTTEGA_IDX`.

**Source of each table:** 🔵 Kigali GTFS · 🟢 my passenger count survey · 🔴 created by the system
**Null?** No = NOT NULL · Yes = may be empty

### Choices used in every table
| Choice | Why |
|---|---|
| **Natural keys for GTFS tables** (agency_id, fare_id, route_id, service_id, trip_id) | The ids come from the official GTFS feed. Keeping them lets every row be traced back to the raw file and lets the survey refer to the same trip number the operator uses. |
| **Surrogate keys (IDENTITY)** for STOP, BUS_TYPE, COUNT_TRIP, OVERLOAD_ALERT, AUDIT_LOG | These rows have no reliable natural id: STOP merges many raw ids into one place, and survey/system rows are created by me or by triggers. |
| **Composite keys** for TRIP_FREQUENCY, TRIP_STOP, PASSENGER_COUNT | The row only makes sense as "this item at this position", e.g. trip 24727494, stop number 3. |
| **Times as `INTERVAL DAY(0) TO SECOND(0)`** | Oracle has no TIME type. An interval stores "time since midnight" (e.g. `+00 06:00:00`), can be compared (`end_time > start_time`) and added to a date. All GTFS times are below 24:00 (checked: hours 04–21). |
| **GPS as `NUMBER(9,6)`** | 6 decimals ≈ 0.1 m precision, enough for a bus stop; 3 digits before the point covers Kigali (-2.03 / 30.22). |
| **Money as `NUMBER(8,2)`** | Exact decimal (no rounding errors); RWF prices are 108–517. |
| **NOT NULL constraints are named too** (`nn_<table>_<column>`) | Oracle stores NOT NULL as a constraint; without a name it would be `SYS_C...`, which the spec forbids. In the tables below "NOT NULL" means a named `nn_` constraint. |

---

## 🔵 AGENCY
**Purpose:** a bus operator (company) in Kigali, e.g. KBS. Source `agency.txt` (3 rows).
**3NF:** created in Phase II to remove a transitive dependency (route → agency_id → agency_name). Now "KBS" is stored once, not on 14 routes.
**Key:** natural `agency_id` (from GTFS). `agency_name` must also be unique.

| Column | Data type | Null? | Constraint | Why / description |
|---|---|---|---|---|
| agency_id | NUMBER(5) | No | `pk_agency` | GTFS operator id (1–3). |
| agency_name | VARCHAR2(50) | No | `uq_agency_agency_name` | Operator name (longest is 13 chars). Two operators cannot have the same name. |

## 🔵 FARE
**Purpose:** a ticket price. Source `fare_attributes.txt` (49 rows).
**3NF:** removes a transitive dependency (route → fare_id → price). One price is shared by several routes.
**Key:** natural `fare_id`.

| Column | Data type | Null? | Constraint | Why / description |
|---|---|---|---|---|
| fare_id | NUMBER(5) | No | `pk_fare` | GTFS fare id (0–48). |
| price | NUMBER(8,2) | No | `ck_fare_price` (price > 0) | Price of one ride in RWF. A free or negative ticket is not possible on KBS. |
| currency | CHAR(3) | No | DEFAULT `'RWF'`, `ck_fare_currency` (= 'RWF') | All Kigali fares are in Rwandan francs; the default saves typing and the check blocks mistakes like `USD`. |

## 🔵 ROUTE
**Purpose:** a bus route, e.g. 101 Remera → CBD. Source `routes.txt` + `fare_rules.txt` (55 rows).
**3NF:** operator and price moved out to AGENCY and FARE; every other column depends only on route_id. `fare_rules.txt` became the FK `fare_id` (each route has at most one fare).
**Key:** natural `route_id` (the number painted on the bus).

| Column | Data type | Null? | Constraint | Why / description |
|---|---|---|---|---|
| route_id | NUMBER(5) | No | `pk_route` | Route number, 101–414. |
| agency_id | NUMBER(5) | No | `fk_route_agency` (NO ACTION) | Operator of the route. Every route must have an operator. |
| fare_id | NUMBER(5) | Yes | `fk_route_fare` (ON DELETE SET NULL) | Fare of the route. Empty for the 2 routes with no fare in the GTFS. |
| long_name | VARCHAR2(60) | No | NOT NULL | Official name, e.g. *KBS - Zone I - 101* (longest 28). |
| description | VARCHAR2(200) | Yes | — | Places served (longest 114). Line breaks are removed during cleaning. |

## 🔵 SERVICE_CALENDAR
**Purpose:** on which days a group of trips runs. Source `calendar.txt` (2 rows: weekdays, weekend).
**3NF:** removes the 7 day flags + dates from TRIP; 220 trips share only 2 patterns.
**Key:** natural `service_id`.

| Column | Data type | Null? | Constraint | Why / description |
|---|---|---|---|---|
| service_id | NUMBER(3) | No | `pk_service_calendar` | 0 = weekdays, 1 = weekend. |
| monday … sunday (7 columns) | NUMBER(1) | No | DEFAULT 0, `ck_service_calendar_monday` … `ck_service_calendar_sunday` (IN (0,1)) | 1 = runs that day. Only 0 or 1 is allowed. |
| start_date | DATE | No | NOT NULL | First valid day (2019-02-25), converted from text `YYYYMMDD`. |
| end_date | DATE | No | `ck_service_calendar_end_date` (end_date ≥ start_date) | Last valid day (2021-02-25). A calendar cannot end before it starts. |

## 🔵 TRIP
**Purpose:** one trip pattern of a route in one direction. Source `trips.txt` (220 rows).
**3NF:** route details and days moved to ROUTE and SERVICE_CALENDAR; `shape_id` dropped (copy of trip_id).
**Key:** natural `trip_id` (8-digit GTFS number).

| Column | Data type | Null? | Constraint | Why / description |
|---|---|---|---|---|
| trip_id | NUMBER(10) | No | `pk_trip` | GTFS trip id (22456199–30460935). |
| route_id | NUMBER(5) | No | `fk_trip_route` (NO ACTION) | Route of the trip. |
| service_id | NUMBER(3) | No | `fk_trip_service_calendar` (NO ACTION) | Days the trip runs. |
| direction_id | NUMBER(1) | No | `ck_trip_direction_id` (IN (0,1)) | GTFS only has 2 directions. Route 101: 1 = Remera → Town. |

## 🔵 TRIP_FREQUENCY
**Purpose:** a time window in which a trip repeats every N seconds. Source `frequencies.txt` (220 rows).
**3NF / 1NF:** a trip can have several windows (a list), so it is a child table, not columns in TRIP.
**Key:** composite (`trip_id`, `start_time`).

| Column | Data type | Null? | Constraint | Why / description |
|---|---|---|---|---|
| trip_id | NUMBER(10) | No | part of `pk_trip_frequency`; `fk_trip_frequency_trip` (ON DELETE CASCADE) | Trip that repeats. |
| start_time | INTERVAL DAY(0) TO SECOND(0) | No | part of `pk_trip_frequency` | Window start, e.g. 06:00. |
| end_time | INTERVAL DAY(0) TO SECOND(0) | No | `ck_trip_frequency_end_time` (end_time > start_time) | Window end, e.g. 10:00. |
| headway_secs | NUMBER(5) | No | `ck_trip_frequency_headway_secs` (> 0) | Seconds between buses (240–2880; 1200 = every 20 min). |

## 🔵 STOP
**Purpose:** one real bus stop (place).
**3NF:** stop name and GPS depend only on the stop, not on the trip, so they moved out of TRIP_STOP. The raw file has one copy of each stop per trip (2,607 ids), so copies are **merged by GPS rounded to 4 decimals (≈ 11 m)** → about **2,075 real places**.
**Key:** surrogate `stop_id` (IDENTITY), because one place replaces many raw ids. The GPS pair must be unique.

| Column | Data type | Null? | Constraint | Why / description |
|---|---|---|---|---|
| stop_id | NUMBER(10) | No | `pk_stop`, GENERATED BY DEFAULT AS IDENTITY | New id of the real place. |
| stop_name | VARCHAR2(60) | Yes | — | One spelling per place (longest raw 45). Empty when the GTFS says "Unknown" (1,749 raw rows), until my survey names it. |
| latitude | NUMBER(9,6) | No | `ck_stop_latitude` (BETWEEN -2.10 AND -1.80) | Kigali only; blocks swapped or wrong coordinates. |
| longitude | NUMBER(9,6) | No | `ck_stop_longitude` (BETWEEN 29.90 AND 30.30) | Kigali only. |
| (latitude, longitude) | | | `uq_stop_latitude_longitude` | Each real place is stored once. |

## 🔵 TRIP_STOP (junction)
**Purpose:** the ordered stops of each trip. **Resolves the many-to-many** TRIP ↔ STOP. Source `stop_times.txt` (2,608 rows).
**3NF:** 1NF split of the repeating group "list of stops" in a trip; stop details moved to STOP.
**Key:** composite (`trip_id`, `stop_sequence`) — checked unique in the raw data (2,608 distinct pairs).

| Column | Data type | Null? | Constraint | Why / description |
|---|---|---|---|---|
| trip_id | NUMBER(10) | No | part of `pk_trip_stop`; `fk_trip_stop_trip` (ON DELETE CASCADE) | Trip. |
| stop_sequence | NUMBER(3) | No | part of `pk_trip_stop`; `ck_trip_stop_stop_sequence` (> 0) | Position on the trip (1–24). |
| stop_id | NUMBER(10) | No | `fk_trip_stop_stop` (NO ACTION) | Merged real place. |
| gtfs_stop_id | NUMBER(10) | No | NOT NULL | Original raw stop id, kept to trace each row back to the raw file. **Not unique:** raw id 30459523 is used twice (correction of Phase II). |
| arrival_time | INTERVAL DAY(0) TO SECOND(0) | No | NOT NULL | Arrival in the GTFS pattern. |
| departure_time | INTERVAL DAY(0) TO SECOND(0) | No | `ck_trip_stop_departure_time` (≥ arrival_time) | The bus cannot leave before it arrives (0 raw rows break this). |

## 🟢 BUS_TYPE
**Purpose:** a kind of bus and how many people it may carry (sticker inside the bus).
**3NF:** capacity depends on the bus type, not on the counted ride (transitive dependency removed from COUNT_TRIP).
**Key:** surrogate IDENTITY; `type_name` unique.

| Column | Data type | Null? | Constraint | Why / description |
|---|---|---|---|---|
| bus_type_id | NUMBER(5) | No | `pk_bus_type`, IDENTITY | Id of the bus type. |
| type_name | VARCHAR2(30) | No | `uq_bus_type_type_name` | e.g. *big bus*, *coaster*. |
| seated_capacity | NUMBER(3) | No | `ck_bus_type_seated_capacity` (≥ 0) | Seats. |
| standing_capacity | NUMBER(3) | No | DEFAULT 0, `ck_bus_type_standing_capacity` (≥ 0) | Standing places allowed. |
| (seated + standing) | | | `ck_bus_type_total_capacity` (> 0) | A bus must carry at least one person. Total capacity is calculated, not stored. |

## 🟢 COUNT_TRIP
**Purpose:** one bus ride I counted (one paper sheet).
**3NF:** header data of the sheet; route/days come through `trip_id`, capacity through `bus_type_id`.
**Key:** surrogate IDENTITY; `sheet_no` unique.

| Column | Data type | Null? | Constraint | Why / description |
|---|---|---|---|---|
| count_trip_id | NUMBER(10) | No | `pk_count_trip`, IDENTITY | Id of the counted ride. |
| trip_id | NUMBER(10) | No | `fk_count_trip_trip` (NO ACTION) | Scheduled trip counted (route 101, direction, window). |
| bus_type_id | NUMBER(5) | No | `fk_count_trip_bus_type` (NO ACTION) | Bus used. |
| sheet_no | NUMBER(5) | No | `uq_count_trip_sheet_no` | Number on the paper sheet; each sheet is entered once. |
| count_date | DATE | No | `ck_count_trip_count_date` (≥ DATE '2026-01-01') | Survey is done during this course; blocks typing errors like 2062. |
| start_time | INTERVAL DAY(0) TO SECOND(0) | No | NOT NULL | Time the bus left the first stop. |
| start_load | NUMBER(3) | No | DEFAULT 0, `ck_count_trip_start_load` (≥ 0) | People already on board when counting began. |
| weather | VARCHAR2(5) | Yes | `ck_count_trip_weather` (IN ('dry','rain')) | Rain changes demand; only two values allowed. |

## 🟢 PASSENGER_COUNT
**Purpose:** people getting on and off at one stop of a counted ride.
**3NF / 1NF:** the sheet's list of stops is a repeating group, so it is a child of COUNT_TRIP. "On board" is calculated (`fn_bus_load`), not stored.
**Key:** composite (`count_trip_id`, `stop_sequence`).

| Column | Data type | Null? | Constraint | Why / description |
|---|---|---|---|---|
| count_trip_id | NUMBER(10) | No | part of `pk_passenger_count`; `fk_passenger_count_count_trip` (ON DELETE CASCADE) | Counted ride. |
| stop_sequence | NUMBER(3) | No | part of `pk_passenger_count`; `ck_passenger_count_stop_sequence` (> 0) | Position on the ride. |
| stop_id | NUMBER(10) | No | `fk_passenger_count_stop` (NO ACTION) | Stop where I counted. |
| time_left | INTERVAL DAY(0) TO SECOND(0) | Yes | — | Time the bus left the stop (may be missed in a crowd). |
| boardings | NUMBER(3) | No | DEFAULT 0, `ck_passenger_count_boardings` (≥ 0) | People who got on. |
| alightings | NUMBER(3) | No | DEFAULT 0, `ck_passenger_count_alightings` (≥ 0) | People who got off. "Not more than on board" needs other rows, so a trigger checks it (Phase V). |
| notes | VARCHAR2(200) | Yes | — | e.g. *people left waiting, bus full*. |

## 🔴 OVERLOAD_ALERT
**Purpose:** created by a trigger when the load after a stop is above the bus capacity.
**3NF:** `capacity` is a snapshot at alert time (a fact about the alert), so it stays correct if BUS_TYPE changes later.
**Key:** surrogate IDENTITY; (`count_trip_id`, `stop_sequence`) unique.

| Column | Data type | Null? | Constraint | Why / description |
|---|---|---|---|---|
| alert_id | NUMBER(10) | No | `pk_overload_alert`, IDENTITY | Id of the alert. |
| count_trip_id | NUMBER(10) | No | `fk_overload_alert_passenger_count` (composite, ON DELETE CASCADE) | Counted ride… |
| stop_sequence | NUMBER(3) | No | (same FK) | …and stop where it happened. |
| (count_trip_id, stop_sequence) | | | `uq_overload_alert_count_trip_id` | At most one alert per stop per ride. |
| passenger_load | NUMBER(4) | No | `ck_overload_alert_passenger_load` (> capacity) | People on board. Named `passenger_load` because LOAD is an Oracle keyword. An alert with load ≤ capacity would be false. |
| capacity | NUMBER(4) | No | `ck_overload_alert_capacity` (> 0) | Capacity at that moment. |
| created_at | DATE | No | DEFAULT SYSDATE | When the alert was raised. |
| status | VARCHAR2(6) | No | DEFAULT 'OPEN', `ck_overload_alert_status` (IN ('OPEN','CLOSED')) | Follow-up status. |

## 🔴 AUDIT_LOG
**Purpose:** every insert/update/delete on the count tables, allowed or denied (Phase VI triggers).
**3NF:** flat log; **no foreign keys on purpose**, so history survives when the rows it describes are deleted.
**Key:** surrogate IDENTITY.

| Column | Data type | Null? | Constraint | Why / description |
|---|---|---|---|---|
| audit_id | NUMBER(10) | No | `pk_audit_log`, IDENTITY | Id of the entry. |
| table_name | VARCHAR2(30) | No | NOT NULL | Table changed. |
| action | VARCHAR2(6) | No | `ck_audit_log_action` (IN ('INSERT','UPDATE','DELETE')) | Kind of change. |
| username | VARCHAR2(128) | No | DEFAULT USER | Database user (not a passenger). 128 = Oracle's max user-name length. |
| action_time | TIMESTAMP | No | DEFAULT SYSTIMESTAMP | Exact moment, with fractions of a second. |
| status | VARCHAR2(7) | No | `ck_audit_log_status` (IN ('ALLOWED','DENIED')) | Result of the restriction rule. |
| details | VARCHAR2(4000) | Yes | — | Old/new values. |

---

## Task 4 — Referential actions

### Rules Oracle supports (in my own words)
| Rule | Oracle support | What happens when the parent changes | When and why to apply it |
|---|---|---|---|
| ON DELETE CASCADE | Supported | Deleting the parent **also deletes all its child rows** automatically. | When the child has no meaning without the parent, e.g. the stop counts of a counted ride. |
| ON DELETE SET NULL | Supported (FK column must be nullable) | The parent is deleted, the child **stays** but its FK becomes empty (NULL). | When the child is still useful on its own and the link is optional, e.g. a route whose fare is withdrawn. |
| NO ACTION / RESTRICT | NO ACTION is the default (no clause). RESTRICT keyword not supported. | Oracle **refuses** to delete the parent while children exist (ORA-02292). | When history must never be lost or the child cannot exist alone, e.g. a route that still has trips. |
| ON UPDATE CASCADE | Not supported in Oracle | — (Oracle never changes child keys for you) | Not available; see key-update note below. |

### Foreign-key decision table (all 12 foreign keys)
| Foreign key name | Child table | Parent table | Rule chosen | Why this rule |
|---|---|---|---|---|
| fk_route_agency | ROUTE | AGENCY | NO ACTION | An operator that still runs routes cannot disappear. |
| fk_route_fare | ROUTE | FARE | **ON DELETE SET NULL** | If a fare is withdrawn, the route still exists; its fare becomes unknown until a new one is set. |
| fk_trip_route | TRIP | ROUTE | NO ACTION | A route with trips (and maybe survey counts) must not be deleted by accident. |
| fk_trip_service_calendar | TRIP | SERVICE_CALENDAR | NO ACTION | Trips cannot be left without running days. |
| fk_trip_frequency_trip | TRIP_FREQUENCY | TRIP | **ON DELETE CASCADE** | A time window has no meaning without its trip. |
| fk_trip_stop_trip | TRIP_STOP | TRIP | **ON DELETE CASCADE** | A trip's stop list belongs only to that trip. |
| fk_trip_stop_stop | TRIP_STOP | STOP | NO ACTION | A stop used by trips cannot be removed; that would break routes. |
| fk_count_trip_trip | COUNT_TRIP | TRIP | NO ACTION | Survey history must never be lost because a schedule changed. |
| fk_count_trip_bus_type | COUNT_TRIP | BUS_TYPE | NO ACTION | Capacity of counted rides must stay known. |
| fk_passenger_count_count_trip | PASSENGER_COUNT | COUNT_TRIP | **ON DELETE CASCADE** | If a sheet was entered by mistake, deleting it removes its stop counts too. |
| fk_passenger_count_stop | PASSENGER_COUNT | STOP | NO ACTION | Counts must keep their stop. |
| fk_overload_alert_passenger_count | OVERLOAD_ALERT | PASSENGER_COUNT | **ON DELETE CASCADE** | An alert about a count that no longer exists would be false. |

CASCADE ×4, SET NULL ×1, NO ACTION ×7 — all three rules are used and demonstrated in `database/tests/09_cascade_tests.sql`.

### How I handle key updates (no ON UPDATE CASCADE in Oracle)
Primary keys in this design are never meant to change: GTFS ids come from the official feed and the other keys are IDENTITY numbers that mean nothing to users. If a key really had to change (e.g. a route renumbered), I would do it in one transaction: insert the parent with the new key, update the children's foreign keys to point to it, then delete the old parent — so no child is ever left without a parent. Oracle's NO ACTION rule also rejects an update of a parent key that still has children (ORA-02292), which protects against a half-done change.

---

## Business rules enforced
| Rule | How |
|---|---|
| Counts and capacities are never negative | CHECK ≥ 0 on boardings, alightings, start_load, capacities |
| Nobody gets off who is not on the bus | trigger (Phase V), needs earlier rows |
| An alert only when load > capacity | `ck_overload_alert_passenger_load` |
| One alert per stop per counted ride | `uq_overload_alert_count_trip_id` |
| Time windows end after they start; buses leave after they arrive | `ck_trip_frequency_end_time`, `ck_trip_stop_departure_time` |
| Each paper sheet entered once | `uq_count_trip_sheet_no` |
| Each real place stored once, inside Kigali | `uq_stop_latitude_longitude`, `ck_stop_latitude`, `ck_stop_longitude` |
| Only known values | CHECK IN lists on direction, day flags, weather, status, action, currency |
