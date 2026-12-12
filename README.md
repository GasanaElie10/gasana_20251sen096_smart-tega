# Smart-Tega: Bus Overcrowding and Peak-Demand Monitor


| | |
|---|---|
| **Student** | NDAMUKUNDA Gasana Elie |
| **Student ID** | 20251SEN096 |
| **Group** | C |
| **Course** | INSY 8311 Database Development with PL/SQL |
| **Instructor** | Eric Maniraguha |
| **University** | Adventist University of Central Africa (AUCA) |

> **One-line pitch:** we count people getting on and off each bus, and warn when a bus is too full.

## Phase Progress
| Phase | Focus | Status | Where |
|---|---|---|---|
| 0 | Research, data source, proposal | ✅ Done | [research log](docs/research/research_log.md) · [proposal](docs/proposal/) · [slides](docs/presentation/) |
| I | Business process modeling (BPMN) | ✅ Done | [Phase I section](#phase-i--business-process-modeling) · [docs/business_process/](docs/business_process/) |
| II | Data sourcing and normalization | ✅ Done | [dataset card](data/dataset_card.md) · [normalization](docs/design/normalization.md) |
| III | Database (PDB) creation | ✅ Done | [database/setup/](database/setup/) · [screenshots/](screenshots/) |
| IV | Tables, data loading and validation | ✅ Done (GTFS data loaded; route 101 survey counts load with `07b_load_survey.sql` after the ride) | [ERD](docs/design/erd.png) · [data dictionary](docs/design/data_dictionary.md) · [database/ddl/](database/ddl/) · [database/dml/](database/dml/) · [database/tests/](database/tests/) · [queries/](queries/) · [screenshots/](screenshots/) |
| V | PL/SQL development: functions, procedures, package, cursor, bulk, window functions, transactions | ✅ Done (45/45 tests pass) | [plsql/README.md](plsql/README.md), [plsql/](plsql/), [tests/](tests/), [test results](tests/test_results.md) |
| VI | Triggers and auditing: weekday/holiday rule, compound trigger, audit log, TKPROF, security | ✅ Done (13 + 15 tests pass) | [plsql/triggers](plsql/triggers/), [plsql/security](plsql/security/), [trace](trace/), [docs/phase6_report.pdf](docs/phase6_report.pdf) |
| VII | Innovation and final presentation | ⏳ Planned | |

## Problem Statement
At peak hours in Kigali, some buses are packed and riders are left waiting at the stop for the next one, while other buses on other routes or at other hours run half empty. Bus operators and the regulator (RURA) do not have a simple view of **which route, at which hour, is overloaded**. Passenger data exists (Tap&Go card taps, GoMetro surveys), but it is either confidential or used only for fares. Without that view, operators cannot move or add buses where they are really needed.

## Objectives
**Main objective:**
Build an Oracle PL/SQL database that records passengers getting on and off Kigali buses at every stop, calculates how many are on board, and flags any trip that goes over the bus's capacity.

**Specific objectives:**
1. Model the Kigali bus network (routes, stops, trips, stop order, frequencies) in normalised (3NF) Oracle tables, using the real Kigali GTFS data.
2. Record on/off passenger counts per stop and calculate the on-board load with PL/SQL functions.
3. Automatically raise an overload alert with a trigger whenever the load is higher than the bus capacity.
4. Produce a nightly report (PL/SQL procedure with cursors, run by a scheduled job) of the most overcrowded routes and hours, and where an extra bus is needed.
5. Audit every change to the passenger counts and block changes outside allowed rules (Phase VI).
6. Show the results live in a Power BI heatmap connected to the Oracle database.

## Data Source
| Source | What it gives | Size | Licence / notes |
|---|---|---|---|
| **Kigali GTFS** (Digital Transport for Africa; data collected by GoMetro for the World Bank / GFDRR, 2019) [gitlab.com/digitaltransport/data/africa/kigali](https://gitlab.com/digitaltransport/data/africa/kigali) | Real Kigali routes, stops (with GPS), trips, stop order and times, frequencies, fares | 55 routes · 2,607 stops · 2,608 stop times · 220 trips | No licence stated; openly published for research. No personal data. Kept unedited in [`data/raw/`](data/raw/) |
| **My own passenger count survey**: route 101 (Remera ↔ Town), peak and off-peak | People getting **on** and **off** at each stop, bus capacity | One row per stop per trip | Collected by me (Phase 0 §4 allows "collect your own with a survey"). Counts only, no personal data. See [`data/survey/`](data/survey/) |

Why a survey: Kigali bus passenger counts are not public (the GoMetro survey data is confidential and Tap&Go data is not published), so I collected my own counts on a real route.

## Innovation
**Option: Analytics dashboard. Tool: Microsoft Power BI**, connected live to the Oracle database.
A **heatmap of how full buses are by route and hour** (green = space, red = over capacity), with filters for route, direction and day, plus a list of open overload alerts. The business rules (load calculation, overload detection) stay in PL/SQL; Power BI only reads the views.

## Database Design
13 tables in Third Normal Form, built in PDB `c_20251sen096_gasana_stega_db` (tables in tablespace `SMARTTEGA_DATA`, indexes in `SMARTTEGA_IDX`).

![Smart-Tega ERD](docs/design/erd.png)

| Table | Source | Stores |
|---|---|---|
| `AGENCY` | Kigali GTFS | A bus operator, e.g. KBS |
| `FARE` | Kigali GTFS | A ticket price in RWF |
| `ROUTE` | Kigali GTFS | A bus route, e.g. 101 Remera – CBD, with its operator and fare |
| `SERVICE_CALENDAR` | Kigali GTFS | On which days a group of trips runs (weekdays / weekend) |
| `TRIP` | Kigali GTFS | One trip pattern of a route in one direction |
| `TRIP_FREQUENCY` | Kigali GTFS | Time window in which a trip repeats, e.g. every 20 min, 06:00–10:00 |
| `STOP` | Kigali GTFS | One real bus stop (name, GPS); raw GTFS copies merged by GPS |
| `TRIP_STOP` | Kigali GTFS | Order and time of each stop on a trip (junction TRIP ↔ STOP) |
| `BUS_TYPE` | My survey | Bus category and capacity (seated + standing) |
| `COUNT_TRIP` | My survey | One bus ride I counted (one paper sheet) |
| `PASSENGER_COUNT` | My survey | People getting on and off at one stop of a counted ride; the load on board is calculated, not stored |
| `OVERLOAD_ALERT` | Trigger | An alert raised when the load is higher than the bus capacity |
| `AUDIT_LOG` | Trigger | Who changed what and when, including denied actions (Phase VI) |

Design documents:
- [Normalization UNF → 3NF and field mapping](docs/design/normalization.md)
- [Data dictionary: data types, constraints, delete rules](docs/design/data_dictionary.md)
- ERD source: [erd.drawio](docs/design/erd.drawio) (diagrams.net)

## Planned PL/SQL Features
| Feature | Where it is used |
|---|---|
| **Function** `fn_bus_load` | Calculates passengers on board after a stop: previous load + boardings − alightings |
| **Function** `fn_occupancy_pct` | Returns load ÷ capacity × 100, used by the views and the dashboard |
| **Procedure** `prc_record_count` | Inserts one stop's on/off counts after checking the stop belongs to the trip |
| **Trigger** `trg_count_overload` | After a count is saved: if load > capacity, it creates an `OVERLOAD_ALERT` automatically |
| **Trigger + custom exception** | Rejects a count where more people get off than are on the bus (negative load) |
| **Explicit cursor** in `prc_nightly_peak_report` | Loops over every route and hour to rank the most overcrowded ones and suggest where an extra bus is needed |
| **Package** `pkg_smart_tega` | Groups the functions and procedures above |
| **Scheduled job** (`DBMS_SCHEDULER`) | Runs the nightly report every night at 23:00 |
| **Audit trigger + restriction rule** | Logs every insert/update/delete on counts and blocks changes outside the allowed rule (Phase VI) |

## Repository Structure
```
data/raw/            raw Kigali GTFS, unedited
data/survey/         my passenger count survey (sheet, method, counts)
docs/research/       research log
docs/proposal/       project proposal
docs/presentation/   slides
docs/business_process/  Phase I BPMN diagram and explanation
docs/design/         normalization, ERD, data dictionary (Phase II, updated in Phase IV)
database/setup/      PDB, user, tablespaces (Phase III)
database/ddl/ dml/ tests/   tables, loading, tests (Phase IV)
queries/             test queries
innovation/          Power BI dashboard
screenshots/         evidence
```

## Phase I – Business Process Modeling
- **Process:** Recording passengers on and off at each stop, detecting overcrowded buses, and the nightly peak-demand report
- **Modeling tool:** diagrams.net (draw.io), BPMN swimlane diagram
- **Published diagram link:** [BPMN diagram (Google Drive)](https://drive.google.com/file/d/10lxQRU8lcPoHQkBdxnsygNnj_7DXJ7ia/view?usp=sharing)
- **Diagram (PDF):** [business_process_diagram.pdf](docs/business_process/business_process_diagram.pdf)
- **Explanation:** [business_process_explanation.pdf](docs/business_process/business_process_explanation.pdf)

## References (APA)
1. Digital Transport for Africa. (2019). *Kigali GTFS* [Data set]. GitLab. https://gitlab.com/digitaltransport/data/africa/kigali
2. Iqbal, S. (2016, December 27). *A public-private partnership to digitize bus fares in Rwanda*. CGAP. https://cgap.org/node/2848
3. Japan International Cooperation Agency & Nippon Koei Co., Ltd. (2019). *Data collection survey on development of urban transport system in Kigali City: Final report*. JICA. https://openjicareport.jica.go.jp/pdf/12345005_02.pdf
4. Kyatha, N., & Taneja, J. (2025). *Recovering origin destination flows from bus CCTV: Early results from Nairobi and Kigali* [Preprint]. arXiv. https://arxiv.org/abs/2512.00424
5. MobilityData. (n.d.). *GTFS schedule reference*. https://gtfs.org/documentation/schedule/reference/
6. Oracle. (2024). *Oracle Database PL/SQL language reference, 23ai*. https://docs.oracle.com/en/database/oracle/oracle-database/23/lnpls/
7. Sörensen, L., & Schlüter, J. (2021). How do contract types and incentives influence driver behavior? An analysis of the Kigali bus network. *Humanities and Social Sciences Communications, 8*, 226. https://doi.org/10.1057/s41599-021-00896-6
8. Yusuf, O., Rasheed, A., & Lindseth, F. (2026). Data-driven predictive modelling of stop-level public transit patterns. *Transportation*. https://doi.org/10.1007/s11116-025-10689-4

Full research log: [docs/research/research_log.md](docs/research/research_log.md)
