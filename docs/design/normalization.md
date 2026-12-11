# Normalization and Logical Design

Phase II · Smart-Tega: Bus Overcrowding and Peak-Demand Monitor
NDAMUKUNDA Gasana Elie · 20251SEN096 · Group C

Raw data: Kigali GTFS (see [`data/dataset_card.md`](../../data/dataset_card.md)) + my route 101 passenger count survey (see [`data/survey/`](../../data/survey/)).

---

## 1. Entities (Task 3)

The raw data arrives as 11 flat files plus one survey sheet. These rules turn them into entities:
- **A repeated value** (the same operator, fare or stop written again and again) becomes its own table.
- **A list** (the stops of a trip, the counts of a survey trip) becomes a child table.
- **A many-to-many relationship** gets a junction table.

### 1.1 Entities from the Kigali GTFS (bus network)

| # | Entity | Comes from | Why it is a separate table | Identifier |
|---|---|---|---|---|
| 1 | **AGENCY** | `agency.txt` | The operator name (KBS, Royal Express, RFTC) would otherwise repeat on all 55 routes | `agency_id` |
| 2 | **FARE** | `fare_attributes.txt` | A price is shared by several routes (49 fares for 55 routes) | `fare_id` |
| 3 | **ROUTE** | `routes.txt` (+ `fare_rules.txt`) | A route (e.g. 101) has many trips; its name and description must be stored once | `route_id` |
| 4 | **SERVICE_CALENDAR** | `calendar.txt` | The weekday/weekend pattern is shared by many trips (178 weekday, 42 weekend) | `service_id` |
| 5 | **TRIP** | `trips.txt` | One trip pattern of a route in one direction; it has a list of stops | `trip_id` |
| 6 | **TRIP_FREQUENCY** | `frequencies.txt` | A list of time windows per trip ("every 20 min, 06:00–10:00"); a trip may run in several windows | `trip_id` + `start_time` |
| 7 | **STOP** | `stops.txt` | One real bus stop (name + GPS). In the raw file each trip has its own copy of the same stop, so the copies are merged into one row per real place | new `stop_id` |
| 8 | **TRIP_STOP** | `stop_times.txt` | **Junction** between TRIP and STOP: a trip visits many stops and a stop is visited by many trips (many-to-many). Holds the order and time | `trip_id` + `stop_sequence` |

**`fare_rules.txt`** is not a separate table. Every route has at most one fare, so the link becomes a foreign key `fare_id` inside ROUTE (one fare → many routes). It is not a many-to-many relationship.

**`shapes.txt`** (135,640 GPS points that draw route lines on a map) is **not used**. It is not needed to measure overcrowding.

### 1.2 Entities from my survey (passenger counts)

| # | Entity | Comes from | Why it is a separate table | Identifier |
|---|---|---|---|---|
| 9 | **BUS_TYPE** | survey sheet header (bus type, capacity) | The capacity (seated + standing) depends only on the type of bus, so it must not repeat on every count | `bus_type_id` |
| 10 | **COUNT_TRIP** | survey sheet header (date, start time, route, direction, sheet no.) | One bus ride that I counted; it has a list of stop counts | `count_trip_id` |
| 11 | **PASSENGER_COUNT** | survey sheet rows (stop, on, off, time) | The list of counts of one counted trip: one row per stop | `count_trip_id` + `stop_sequence` |

### 1.3 Entities created by the system

| # | Entity | Filled by | Why it is a separate table | Identifier |
|---|---|---|---|---|
| 12 | **OVERLOAD_ALERT** | trigger (Phase VI) | One alert each time the load after a stop is higher than the bus capacity | `alert_id` |
| 13 | **AUDIT_LOG** | audit trigger (Phase VI) | One row per insert, update or delete on the counts, allowed or denied | `audit_id` |

### 1.4 Relationships

| Parent | Child | Cardinality | Meaning |
|---|---|---|---|
| AGENCY | ROUTE | 1 → many | an operator runs many routes; every route has one operator |
| FARE | ROUTE | 1 → many (optional) | a fare can apply to many routes; a route may have no fare (2 routes) |
| ROUTE | TRIP | 1 → many | a route has many trips |
| SERVICE_CALENDAR | TRIP | 1 → many | a calendar pattern is used by many trips |
| TRIP | TRIP_FREQUENCY | 1 → many | a trip runs in one or more time windows |
| TRIP | TRIP_STOP | 1 → many | a trip has many ordered stops |
| STOP | TRIP_STOP | 1 → many | a stop appears on many trips |
| TRIP | COUNT_TRIP | 1 → many (optional) | a scheduled trip can be counted many times, or never |
| BUS_TYPE | COUNT_TRIP | 1 → many | each counted ride used one type of bus |
| COUNT_TRIP | PASSENGER_COUNT | 1 → many | a counted ride has one count per stop |
| STOP | PASSENGER_COUNT | 1 → many | a stop has counts from many rides |
| PASSENGER_COUNT | OVERLOAD_ALERT | 1 → 0..1 | a count raises at most one alert |

TRIP ↔ STOP is the only many-to-many relationship. **TRIP_STOP** resolves it.

**13 entities in total** (the phase asks for at least 5).

---

## 2. Normalization UNF → 1NF → 2NF → 3NF (Task 4)

All rows below are **real**: route 101, trip `24727494` (Remera → Town, weekday morning), taken from the raw GTFS files.

### 2.1 UNF: one unnormalised record per trip

If all the GTFS files are joined back together, one trip looks like a single nested record:

```
{ trip_id: 24727494, direction_id: 1,
  route: { route_id: "101", short_name: "101", long_name: "KBS - Zone I - 101",
           desc: "Remera Taxi Park-Sonatubes-Rwandex-CBD",
           agency: { agency_id: 1, agency_name: "KBS" },
           fare:   { fare_id: 0, price: 220, currency: "RWF" } },
  service: { service_id: 0, days: "Mon-Fri", start: "20190225", end: "20210225" },
  frequencies: [ { start: "06:00:00", end: "10:00:00", headway_secs: 1200 } ],
  stops: [
    { seq: 1, stop_id: 24727495,   name: "remera bus park", lat: -1.959267, lon: 30.119753, arr: "06:57:04", dep: "06:57:04" },
    { seq: 2, stop_id: 1000000006, name: "Unknown",         lat: -1.961680, lon: 30.111098, arr: "07:01:47", dep: "07:01:47" },
    { seq: 3, stop_id: 1000000007, name: "Unknown",         lat: -1.967843, lon: 30.102077, arr: "07:06:31", dep: "07:06:31" },
    { seq: 4, stop_id: 24727496,   name: "sonatubes stop",  lat: -1.967280, lon: 30.091096, arr: "07:11:15", dep: "07:11:15" },
    { seq: 5, stop_id: 24727497,   name: "Cher stop",       lat: -1.967607, lon: 30.082885, arr: "07:13:27", dep: "07:13:27" },
    ... 14 stops in total ] }
```

**Problem:** the record holds two **repeating groups**, the list of `stops` and the list of `frequencies`. A cell cannot hold a list.

### 2.2 1NF: remove the repeating groups

**Split 1:** the list of stops becomes one row per trip per stop. **Removed: repeating group** (a trip had a list of stops in one record).
**Split 2:** the list of frequency windows becomes its own table, because it is a second, independent list. **Removed: repeating group** (a trip can run in several time windows).

**TRIP_STOP_1NF**, key = (`trip_id`, `stop_sequence`)

| trip_id | stop_sequence | stop_id | stop_name | lat | lon | arrival | departure | route_id | route_long_name | agency_id | agency_name | fare_id | price | direction_id | service_id |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 24727494 | 1 | 24727495 | remera bus park | -1.959267 | 30.119753 | 06:57:04 | 06:57:04 | 101 | KBS - Zone I - 101 | 1 | KBS | 0 | 220 | 1 | 0 |
| 24727494 | 2 | 1000000006 | Unknown | -1.961680 | 30.111098 | 07:01:47 | 07:01:47 | 101 | KBS - Zone I - 101 | 1 | KBS | 0 | 220 | 1 | 0 |
| 24727494 | 3 | 1000000007 | Unknown | -1.967843 | 30.102077 | 07:06:31 | 07:06:31 | 101 | KBS - Zone I - 101 | 1 | KBS | 0 | 220 | 1 | 0 |
| 24727494 | 4 | 24727496 | sonatubes stop | -1.967280 | 30.091096 | 07:11:15 | 07:11:15 | 101 | KBS - Zone I - 101 | 1 | KBS | 0 | 220 | 1 | 0 |

**TRIP_FREQUENCY**, key = (`trip_id`, `start_time`)

| trip_id | start_time | end_time | headway_secs |
|---|---|---|---|
| 24727494 | 06:00:00 | 10:00:00 | 1200 |
| 24729990 | 06:00:00 | 10:00:00 | 1200 |
| 24626201 | 15:00:00 | 18:00:00 | 1200 |

Every cell now holds one value, but route, agency, fare and trip data **repeat on every stop row** (14 times for this trip alone).

### 2.3 2NF: remove partial dependencies

The key of TRIP_STOP_1NF is (`trip_id`, `stop_sequence`). `route_id`, `route_long_name`, `agency_id`, `agency_name`, `fare_id`, `price`, `direction_id` and `service_id` depend **only on `trip_id`**, which is part of the key.
**Split 3:** they move to a TRIP table. **Removed: partial dependency** (trip details depended on `trip_id` alone, not on the whole key).

**TRIP_STOP_2NF**, key = (`trip_id`, `stop_sequence`)

| trip_id | stop_sequence | stop_id | stop_name | lat | lon | arrival | departure |
|---|---|---|---|---|---|---|---|
| 24727494 | 1 | 24727495 | remera bus park | -1.959267 | 30.119753 | 06:57:04 | 06:57:04 |
| 24727494 | 2 | 1000000006 | Unknown | -1.961680 | 30.111098 | 07:01:47 | 07:01:47 |
| 24727494 | 3 | 1000000007 | Unknown | -1.967843 | 30.102077 | 07:06:31 | 07:06:31 |
| 24727494 | 4 | 24727496 | sonatubes stop | -1.967280 | 30.091096 | 07:11:15 | 07:11:15 |

**TRIP_2NF**, key = `trip_id`

| trip_id | route_id | route_long_name | agency_id | agency_name | fare_id | price | direction_id | service_id |
|---|---|---|---|---|---|---|---|---|
| 24727494 | 101 | KBS - Zone I - 101 | 1 | KBS | 0 | 220 | 1 | 0 |
| 24729990 | 101 | KBS - Zone I - 101 | 1 | KBS | 0 | 220 | 0 | 0 |
| 24626201 | 101 | KBS - Zone I - 101 | 1 | KBS | 0 | 220 | 0 | 0 |

### 2.4 3NF: remove transitive dependencies

**Split 4:** in TRIP_STOP_2NF, `stop_name`, `lat` and `lon` depend on `stop_id`, which is not the key. They move to **STOP**. **Removed: transitive dependency** (trip_id + sequence → stop_id → stop name/GPS).

**Split 5:** in TRIP_2NF, `route_long_name`, `agency_id` and `fare_id` depend on `route_id`, which is not the key. They move to **ROUTE**. **Removed: transitive dependency** (trip_id → route_id → route details).

**Split 6:** in ROUTE, `agency_name` depends on `agency_id`. It moves to **AGENCY**. **Removed: transitive dependency** (route_id → agency_id → agency_name).

**Split 7:** in ROUTE, `price` and `currency` depend on `fare_id`. They move to **FARE**. **Removed: transitive dependency** (route_id → fare_id → price).

**Split 8:** in TRIP, the weekday flags and start/end dates depend on `service_id`. They move to **SERVICE_CALENDAR**. **Removed: transitive dependency** (trip_id → service_id → days).

**Result in 3NF:**

**TRIP_STOP** (`trip_id`, `stop_sequence`) → `stop_id`, `arrival_time`, `departure_time`

| trip_id | stop_sequence | stop_id | arrival_time | departure_time |
|---|---|---|---|---|
| 24727494 | 1 | 24727495 | 06:57:04 | 06:57:04 |
| 24727494 | 2 | 1000000006 | 07:01:47 | 07:01:47 |
| 24727494 | 3 | 1000000007 | 07:06:31 | 07:06:31 |
| 24727494 | 4 | 24727496 | 07:11:15 | 07:11:15 |

**STOP** (`stop_id`) → `stop_name`, `lat`, `lon`

| stop_id | stop_name | lat | lon |
|---|---|---|---|
| 24727495 | remera bus park | -1.959267 | 30.119753 |
| 1000000006 | Unknown | -1.961680 | 30.111098 |
| 24727496 | sonatubes stop | -1.967280 | 30.091096 |
| 24727497 | Cher stop | -1.967607 | 30.082885 |

**TRIP** (`trip_id`) → `route_id`, `service_id`, `direction_id`

| trip_id | route_id | service_id | direction_id |
|---|---|---|---|
| 24727494 | 101 | 0 | 1 |
| 24729990 | 101 | 0 | 0 |
| 24626201 | 101 | 0 | 0 |

**ROUTE** (`route_id`) → `agency_id`, `fare_id`, `short_name`, `long_name`, `description`

| route_id | agency_id | fare_id | short_name | long_name | description |
|---|---|---|---|---|---|
| 101 | 1 | 0 | 101 | KBS - Zone I - 101 | Remera Taxi Park-Sonatubes-Rwandex-CBD |
| 103 | 1 | 2 | 103 | KBS - Zone I - 103 | Rubilizi-Kabeza-Remera-Sonatubes-Rwandex-CBD |
| 112 | 1 | 0 | 112 | KBS - Zone I - 112 | RemeraTaxi Park-Sonatubes-Rwandex-Nyabugogo Taxi Park |

**AGENCY** (`agency_id`) → `agency_name`

| agency_id | agency_name |
|---|---|
| 1 | KBS |
| 2 | Royal Express |
| 3 | RFTC |

**FARE** (`fare_id`) → `price`, `currency`

| fare_id | price | currency |
|---|---|---|
| 0 | 220 | RWF |
| 1 | 517 | RWF |
| 2 | 341 | RWF |

**SERVICE_CALENDAR** (`service_id`) → days, `start_date`, `end_date`

| service_id | mon | tue | wed | thu | fri | sat | sun | start_date | end_date |
|---|---|---|---|---|---|---|---|---|---|
| 0 | 1 | 1 | 1 | 1 | 1 | 0 | 0 | 20190225 | 20210225 |
| 1 | 0 | 0 | 0 | 0 | 0 | 1 | 1 | 20190225 | 20210225 |

**TRIP_FREQUENCY** stays as in 1NF: it is already in 3NF.

Route 101 (`fare_id` 0) and route 112 (`fare_id` 0) now share **one** FARE row (220 RWF), and all KBS routes share **one** AGENCY row. No value is stored twice.

### 2.5 The duplicate stop problem (STOP)

In the raw file **each trip has its own copy of each stop**: 2,607 stop records but only 457 different names (ignoring the 1,749 "Unknown"). The same real place appears under several `stop_id`s and spellings, for example:

| raw stop_id | stop_name | lat | lon |
|---|---|---|---|
| 24727496 | sonatubes stop | -1.967280 | 30.091096 |
| 24730001 | sonatubes | -1.964297 | 30.105688 |
| 24626210 | sonatube | -1.967341 | 30.102729 |
| 22907890 | sonatube | -1.967943 | 30.101959 |

In 3NF, **STOP holds one row per real place**. The copies are merged by **GPS distance** (stops a few metres apart are the same place), **not by name**: "sonatube(s)" appears at points up to about 2 km apart (a long road junction), and 1,749 stops have no name at all. TRIP_STOP keeps the original GTFS stop id so every row can be traced back to the raw file. The merge rule, fixed in Phase IV: GPS rounded to 4 decimals (about 11 m), which turns 2,607 raw stop ids into about 2,075 real places. The original id is **not unique** in TRIP_STOP: raw id 30459523 is used twice in `stop_times.txt`.

### 2.6 Survey data: from counting sheet to 3NF

*Example values only: the real counts come from my route 101 survey.*

**UNF:** one counting sheet = a header + a list of stops.

```
{ sheet_no: 1, date: "2026-12-15", start_time: "07:10", route: "101", direction: 1,
  bus_type: "big bus", seated: 30, standing: 40,
  counts: [ { seq: 1, stop: "remera bus park", on: 45, off: 0,  time_left: "07:12" },
            { seq: 4, stop: "sonatubes stop",  on: 20, off: 2,  time_left: "07:24" },
            { seq: 6, stop: "rwandex stop",    on: 15, off: 3,  time_left: "07:31" } ... ] }
```

**1NF:** the list of counts becomes one row per stop. **Removed: repeating group.**

| sheet_no | stop_sequence | date | start_time | route | direction | bus_type | seated | standing | stop_name | boardings | alightings |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 1 | 1 | 2026-12-15 | 07:10 | 101 | 1 | big bus | 30 | 40 | remera bus park | 45 | 0 |
| 1 | 4 | 2026-12-15 | 07:10 | 101 | 1 | big bus | 30 | 40 | sonatubes stop | 20 | 2 |
| 1 | 6 | 2026-12-15 | 07:10 | 101 | 1 | big bus | 30 | 40 | rwandex stop | 15 | 3 |

**2NF:** `date`, `start_time`, `route`, `direction` and `bus_type` depend only on `sheet_no`, so they move to **COUNT_TRIP**. **Removed: partial dependency.**
**3NF:**
- `seated` and `standing` depend on `bus_type` → **BUS_TYPE**. **Removed: transitive dependency.**
- `route` + `direction` identify a scheduled **TRIP**, so COUNT_TRIP keeps only `trip_id`. **Removed: transitive dependency.**
- `stop_name` depends on the stop → PASSENGER_COUNT keeps only `stop_id` (a link to STOP). **Removed: transitive dependency.**

| Table | Example row |
|---|---|
| **BUS_TYPE** (`bus_type_id`) | 1 · big bus · seated 30 · standing 40 |
| **COUNT_TRIP** (`count_trip_id`) | 1 · trip 24727494 · 2026-12-15 · 07:10 · bus_type 1 |
| **PASSENGER_COUNT** (`count_trip_id`, `stop_sequence`) | 1 · 4 · stop 24727496 · on 20 · off 2 |

**Passengers on board** is **not stored** as raw data: it is **calculated** (previous load + on − off) by the function `fn_bus_load`. Storing it would create a value that depends on other rows. If it is kept for speed in Phase IV, only the trigger may write it.

### 2.7 System tables

**OVERLOAD_ALERT** (`alert_id`) → `count_trip_id`, `stop_sequence`, passenger_load, capacity, created_at, status. It is created by a trigger, not loaded from the raw data.
**AUDIT_LOG** (`audit_id`) → table, action, username, time, allowed/denied. It is created by triggers, has no foreign keys, and keeps history even when the rows it describes are deleted.

## 3. Field mapping: raw field → table.column (Task 5)

Every raw field either goes to a table column or is dropped with a reason. The **Conversion / cleaning** column is the cleaning checklist for Phase IV. All GTFS values arrive as **text**.

### 3.1 Kigali GTFS

| Raw file.field | Target table.column | Conversion / cleaning (Phase IV) |
|---|---|---|
| `agency.agency_id` | AGENCY.agency_id | text → number |
| `agency.agency_name` | AGENCY.agency_name | trim spaces |
| `agency.agency_url` | **dropped** | empty in 3 of 3 rows |
| `agency.agency_timezone` | **dropped** | empty in 3 of 3 rows; all routes are in Kigali (one time zone) |
| `routes.route_id` | ROUTE.route_id | keep as a text code (e.g. `101`) |
| `routes.agency_id` | ROUTE.agency_id (FK → AGENCY) | text → number |
| `routes.route_short_name` | **dropped** | identical to `route_id` in 55 of 55 rows (would store the same value twice) |
| `routes.route_long_name` | ROUTE.long_name | trim spaces |
| `routes.route_type` | **dropped** | always `3` (bus) in 55 of 55 rows |
| `routes.route_desc` | ROUTE.description | remove line breaks inside the text (14 rows); empty → NULL (2 rows) |
| `fare_rules.fare_id` | ROUTE.fare_id (FK → FARE) | text → number; one fare per route |
| `fare_rules.route_id` | (used to find the ROUTE row) | **9 rows** point to routes that do not exist → not loaded; **2 routes** without a fare → `fare_id` NULL |
| `fare_attributes.fare_id` | FARE.fare_id | text → number |
| `fare_attributes.price` | FARE.price | text → number; check > 0 |
| `fare_attributes.currency_type` | FARE.currency | always `RWF` |
| `fare_attributes.payment_method` | **dropped** | always `0` in 49 of 49 rows |
| `fare_attributes.transfers` | **dropped** | always `0` in 49 of 49 rows |
| `fare_attributes.agency_id` | **dropped** | the operator is already known through ROUTE.agency_id; keeping it in FARE would store it twice |
| `calendar.service_id` | SERVICE_CALENDAR.service_id | text → number |
| `calendar.monday` … `sunday` | SERVICE_CALENDAR.monday … sunday | text → number flag (0 or 1) |
| `calendar.start_date`, `end_date` | SERVICE_CALENDAR.start_date, end_date | text `YYYYMMDD` → DATE |
| `calendar_dates.*` | **dropped** | file has 0 rows (no exceptions) |
| `trips.trip_id` | TRIP.trip_id | text → number |
| `trips.route_id` | TRIP.route_id (FK → ROUTE) | none |
| `trips.service_id` | TRIP.service_id (FK → SERVICE_CALENDAR) | text → number |
| `trips.direction_id` | TRIP.direction_id | text → number; must be 0 or 1 (109 × 0, 111 × 1) |
| `trips.shape_id` | **dropped** | identical to `trip_id` in 220 of 220 rows, and `shapes.txt` is not used |
| `frequencies.trip_id` | TRIP_FREQUENCY.trip_id (FK → TRIP) | text → number |
| `frequencies.start_time`, `end_time` | TRIP_FREQUENCY.start_time, end_time | text `HH:MI:SS` → time (seconds after midnight or INTERVAL) |
| `frequencies.headway_secs` | TRIP_FREQUENCY.headway_secs | text → number; must be > 0 (values 240–2,880) |
| `stops.stop_id` | TRIP_STOP.gtfs_stop_id (kept for tracing, not unique) | text → number; used to build the merge map raw stop → STOP |
| `stops.stop_name` | STOP.stop_name | trim; one spelling per place (82 places have 2–6 spellings); `Unknown` (1,749) → NULL until named by survey |
| `stops.stop_lat`, `stop_lon` | STOP.latitude, longitude | text → number (6 decimals); copies of one place merged by GPS rounded to 4 decimals (≈ 11 m) |
| `stop_times.trip_id` | TRIP_STOP.trip_id (FK → TRIP) | text → number |
| `stop_times.stop_sequence` | TRIP_STOP.stop_sequence | text → number |
| `stop_times.stop_id` | TRIP_STOP.stop_id (FK → STOP) | replaced by the merged STOP id through the merge map |
| `stop_times.arrival_time` | TRIP_STOP.arrival_time | text `HH:MI:SS` → time |
| `stop_times.departure_time` | TRIP_STOP.departure_time | text `HH:MI:SS` → time; equal to arrival in 2,523 of 2,608 rows |
| `shapes.*` (4 fields) | **dropped** | 135,640 map-drawing points; not needed to measure overcrowding |

### 3.2 Survey (`data/survey/route101_counts.csv`)

| Survey field | Target table.column | Conversion / cleaning (Phase IV) |
|---|---|---|
| `sheet_no` | COUNT_TRIP.sheet_no | text → number; unique |
| `survey_date` | COUNT_TRIP.count_date | text → DATE |
| `trip_start_time` | COUNT_TRIP.start_time | text `HH:MI` → time |
| `route_id` + `direction_id` (+ start time) | COUNT_TRIP.trip_id (FK → TRIP) | look up the TRIP of route 101 in that direction whose frequency window contains the start time |
| `bus_type` | BUS_TYPE.type_name → COUNT_TRIP.bus_type_id (FK) | one spelling per type ("big bus", "coaster") |
| `capacity_seated`, `capacity_standing` | BUS_TYPE.seated_capacity, standing_capacity | text → number; ≥ 0 |
| `start_load` | COUNT_TRIP.start_load | text → number; people already on board when counting began |
| `weather` | COUNT_TRIP.weather | `dry` or `rain` |
| `stop_sequence` | PASSENGER_COUNT.stop_sequence | text → number |
| `gtfs_stop_id` | PASSENGER_COUNT.stop_id (FK → STOP) | through the same merge map as the GTFS stops |
| `gtfs_stop_name` | **dropped** | already stored in STOP (copied on the sheet only to help counting) |
| `real_stop_name` | STOP.stop_name | fills the name of stops that are `Unknown` in the GTFS |
| `time_left` | PASSENGER_COUNT.time_left | text `HH:MI` → time |
| `boardings` | PASSENGER_COUNT.boardings | text → number; ≥ 0 |
| `alightings` | PASSENGER_COUNT.alightings | text → number; ≥ 0 and not more than the people on board |
| `notes` | PASSENGER_COUNT.notes | trim; optional |

**Calculated, not loaded:** passengers on board after each stop (`fn_bus_load`) and occupancy % (`fn_occupancy_pct`).
