# Data Dictionary (logical)

Phase II, Task 6 · Smart-Tega: Bus Overcrowding and Peak-Demand Monitor
NDAMUKUNDA Gasana Elie · 20251SEN096 · Group C

Logical design only. Oracle data types and sizes are added in Phase IV.
**Key:** PK = primary key · FK = foreign key · **Req** = required (NOT NULL) · **Uniq** = value must be unique

Source of each table: 🔵 Kigali GTFS · 🟢 my passenger count survey · 🔴 created by the system

---

## 🔵 AGENCY
A bus operator (company) in Kigali. Source: `agency.txt` (3 rows).

| Column | Key | Meaning | Req | Uniq |
|---|---|---|---|---|
| agency_id | PK | Identifier of the operator (from GTFS) | Yes | Yes |
| agency_name | | Operator name, e.g. *KBS*, *Royal Express*, *RFTC* | Yes | Yes |

## 🔵 FARE
A ticket price. Source: `fare_attributes.txt` (49 rows).

| Column | Key | Meaning | Req | Uniq |
|---|---|---|---|---|
| fare_id | PK | Identifier of the fare (from GTFS) | Yes | Yes |
| price | | Price of one ride; must be greater than 0 (108–517) | Yes | No |
| currency | | Currency of the price, always `RWF` | Yes | No |

## 🔵 ROUTE
A bus route, e.g. *101 Remera Taxi Park–Sonatubes–Rwandex–CBD*. Source: `routes.txt` + `fare_rules.txt` (55 rows).

| Column | Key | Meaning | Req | Uniq |
|---|---|---|---|---|
| route_id | PK | Route number as used on the bus, e.g. `101` | Yes | Yes |
| agency_id | FK → AGENCY | Operator that runs the route | Yes | No |
| fare_id | FK → FARE | Fare charged on this route. Empty for 2 routes with no fare in the data | No | No |
| long_name | | Official route name, e.g. *KBS - Zone I - 101* | Yes | No |
| description | | Main places served, e.g. *Remera Taxi Park-Sonatubes-Rwandex-CBD* | No | No |

## 🔵 SERVICE_CALENDAR
On which days a group of trips runs. Source: `calendar.txt` (2 rows).

| Column | Key | Meaning | Req | Uniq |
|---|---|---|---|---|
| service_id | PK | Identifier: `0` = weekdays, `1` = weekend | Yes | Yes |
| monday … sunday | | 7 flags: 1 = runs on that day, 0 = does not | Yes | No |
| start_date | | First date the calendar is valid | Yes | No |
| end_date | | Last date the calendar is valid; must not be before start_date | Yes | No |

## 🔵 TRIP
One trip pattern of a route in one direction. Source: `trips.txt` (220 rows).

| Column | Key | Meaning | Req | Uniq |
|---|---|---|---|---|
| trip_id | PK | Identifier of the trip (from GTFS) | Yes | Yes |
| route_id | FK → ROUTE | Route this trip belongs to | Yes | No |
| service_id | FK → SERVICE_CALENDAR | Days on which the trip runs | Yes | No |
| direction_id | | Direction of travel: 0 or 1 (e.g. for route 101, 1 = Remera → Town) | Yes | No |

## 🔵 TRIP_FREQUENCY
A time window in which a trip repeats at a fixed interval. Source: `frequencies.txt` (220 rows).

| Column | Key | Meaning | Req | Uniq |
|---|---|---|---|---|
| trip_id | PK, FK → TRIP | Trip that repeats | Yes | Yes (with start_time) |
| start_time | PK | Start of the window, e.g. 06:00 | Yes | Yes (with trip_id) |
| end_time | | End of the window, e.g. 10:00; must be after start_time | Yes | No |
| headway_secs | | Seconds between two buses, e.g. 1200 = every 20 min; must be > 0 | Yes | No |

## 🔵 STOP
One real bus stop (place). Copies of the same place in the raw data are merged into one row. Source: `stops.txt` (2,607 raw records → fewer real places).

| Column | Key | Meaning | Req | Uniq |
|---|---|---|---|---|
| stop_id | PK | New identifier of the real place | Yes | Yes |
| stop_name | | Name of the stop, one spelling per place, e.g. *sonatubes*. Empty when the GTFS says "Unknown" and the survey has not named it yet | No | No |
| latitude | | GPS latitude (Kigali: about -2.03 to -1.87) | Yes | Yes (with longitude) |
| longitude | | GPS longitude (Kigali: about 29.97 to 30.22) | Yes | Yes (with latitude) |

## 🔵 TRIP_STOP
**Junction table** between TRIP and STOP: the ordered list of stops of each trip. Source: `stop_times.txt` (2,608 rows).

| Column | Key | Meaning | Req | Uniq |
|---|---|---|---|---|
| trip_id | PK, FK → TRIP | Trip | Yes | Yes (with stop_sequence) |
| stop_sequence | PK | Position of the stop on the trip: 1, 2, 3… | Yes | Yes (with trip_id) |
| stop_id | FK → STOP | Real place where the bus stops | Yes | No |
| gtfs_stop_id | | Original stop id in the raw GTFS, kept to trace every row back to the raw file | Yes | Yes |
| arrival_time | | Time the bus arrives at the stop in the GTFS pattern | Yes | No |
| departure_time | | Time the bus leaves; not before arrival_time | Yes | No |

## 🟢 BUS_TYPE
A type of bus and how many people it can carry. Source: survey sheet header.

| Column | Key | Meaning | Req | Uniq |
|---|---|---|---|---|
| bus_type_id | PK | Identifier of the bus type | Yes | Yes |
| type_name | | Name, e.g. *big bus*, *coaster* | Yes | Yes |
| seated_capacity | | Number of seats (from the sticker in the bus); ≥ 0 | Yes | No |
| standing_capacity | | Number of standing places allowed; ≥ 0 | Yes | No |

**Total capacity** = seated + standing. It is calculated, not stored.

## 🟢 COUNT_TRIP
One bus ride that I counted (one counting sheet). Source: survey sheet header.

| Column | Key | Meaning | Req | Uniq |
|---|---|---|---|---|
| count_trip_id | PK | Identifier of the counted ride | Yes | Yes |
| trip_id | FK → TRIP | Scheduled trip that was counted (route 101 in one direction and time window) | Yes | No |
| bus_type_id | FK → BUS_TYPE | Type of bus used on this ride | Yes | No |
| sheet_no | | Number written on the paper sheet | Yes | Yes |
| count_date | | Date of the ride | Yes | No |
| start_time | | Time the bus left the first stop | Yes | No |
| start_load | | People already on board when counting began; ≥ 0 | Yes | No |
| weather | | `dry` or `rain` | No | No |

## 🟢 PASSENGER_COUNT
People getting on and off at one stop of a counted ride. Source: survey sheet rows.

| Column | Key | Meaning | Req | Uniq |
|---|---|---|---|---|
| count_trip_id | PK, FK → COUNT_TRIP | Counted ride | Yes | Yes (with stop_sequence) |
| stop_sequence | PK | Position of the stop on the ride: 1, 2, 3… | Yes | Yes (with count_trip_id) |
| stop_id | FK → STOP | Stop where the count was made | Yes | No |
| time_left | | Time the bus left the stop | No | No |
| boardings | | People who got **on**; ≥ 0 | Yes | No |
| alightings | | People who got **off**; ≥ 0 and not more than the people on board | Yes | No |
| notes | | Remarks, e.g. *people left waiting, bus full* | No | No |

**Passengers on board** after a stop = on board before + boardings − alightings. It is calculated by `fn_bus_load`, not stored as raw data.

## 🔴 OVERLOAD_ALERT
Created automatically by a trigger when the load after a stop is higher than the bus capacity.

| Column | Key | Meaning | Req | Uniq |
|---|---|---|---|---|
| alert_id | PK | Identifier of the alert | Yes | Yes |
| count_trip_id | FK → PASSENGER_COUNT | Counted ride where the overload happened | Yes | Yes (with stop_sequence) |
| stop_sequence | FK → PASSENGER_COUNT | Stop where the overload happened | Yes | Yes (with count_trip_id): at most one alert per count |
| load | | Passengers on board when the alert was raised | Yes | No |
| capacity | | Bus capacity at that moment, kept so the alert stays correct even if BUS_TYPE changes later | Yes | No |
| created_at | | Date and time the alert was created | Yes | No |
| status | | `OPEN` or `CLOSED` | Yes | No |

## 🔴 AUDIT_LOG
Created by audit triggers: every insert, update or delete on the counts, allowed or denied. **No foreign keys**, so the history stays even when the rows it describes are deleted.

| Column | Key | Meaning | Req | Uniq |
|---|---|---|---|---|
| audit_id | PK | Identifier of the log entry | Yes | Yes |
| table_name | | Table that was changed, e.g. PASSENGER_COUNT | Yes | No |
| action | | `INSERT`, `UPDATE` or `DELETE` | Yes | No |
| username | | Database user who did it (e.g. `GASANA_ADMIN`), not a passenger | Yes | No |
| action_time | | Date and time of the action | Yes | No |
| status | | `ALLOWED` or `DENIED` (by the restriction rule) | Yes | No |
| details | | Short description, e.g. old and new values | No | No |

---

## Business rules shown in this dictionary
| Rule | Where |
|---|---|
| A count can never be negative | PASSENGER_COUNT.boardings, alightings ≥ 0 |
| Nobody can get off who is not on the bus | alightings ≤ passengers on board (checked by trigger) |
| A bus is overcrowded when load > seated + standing capacity | OVERLOAD_ALERT created by trigger |
| One alert per stop per counted ride | OVERLOAD_ALERT (count_trip_id, stop_sequence) unique |
| A time window must end after it starts | TRIP_FREQUENCY.end_time > start_time |
| Each counting sheet is entered once | COUNT_TRIP.sheet_no unique |
| Each real place is stored once | STOP (latitude, longitude) unique |
