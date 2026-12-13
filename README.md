# Smart-Tega: Bus Overcrowding and Peak-Demand Monitor


| | |
|---|---|
| **Student** | NDAMUKUNDA Gasana Elie |
| **Student ID** | 20251SEN096 |
| **Group** | C |
| **Course** | INSY 8311 Database Development with PL/SQL |
| **Instructor** | Eric Maniraguha |
| **University** | Adventist University of Central Africa (AUCA) |
| **PDB name** | `c_20251sen096_gasana_stega_db` |
| **GitHub** | https://github.com/GasanaElie10/gasana_20251sen096_smart-tega |

> **One-line pitch:** we count people getting on and off each bus, and warn when a bus is too full.

## Phase Progress
| Phase | Focus | Status | Where |
|---|---|---|---|
| 0 | Research, data source, proposal | ✅ Done | [research log](docs/research/research_log.md) · [proposal](docs/proposal/) · [slides](docs/presentation/) |
| I | Business process modeling (BPMN) | ✅ Done | [Phase I section](#phase-i--business-process-modeling) · [docs/business_process/](docs/business_process/) |
| II | Data sourcing and normalization | ✅ Done | [dataset card](data/dataset_card.md) · [normalization](docs/design/normalization.md) |
| III | Database (PDB) creation | ✅ Done | [database/setup/](database/setup/) · [screenshots/](screenshots/) |
| IV | Tables, data loading and validation | ✅ Done (GTFS data loaded; route 101 counts loaded with `07b_load_survey.sql`, currently simulated test data) | [ERD](docs/design/erd.png) · [data dictionary](docs/design/data_dictionary.md) · [database/ddl/](database/ddl/) · [database/dml/](database/dml/) · [database/tests/](database/tests/) · [queries/](queries/) · [screenshots/](screenshots/) |
| V | PL/SQL development: functions, procedures, package, cursor, bulk, window functions, transactions | ✅ Done (45/45 tests pass) | [plsql/README.md](plsql/README.md), [plsql/](plsql/), [tests/](tests/), [test results](tests/test_results.md) |
| VI | Triggers and auditing: weekday/holiday rule, compound trigger, audit log, TKPROF, security | ✅ Done (13 + 15 tests pass) | [plsql/triggers](plsql/triggers/), [plsql/security](plsql/security/), [trace](trace/), [docs/phase6_report.pdf](docs/phase6_report.pdf) |
| VII | Innovation, data pipeline and final presentation | ✅ Done | [innovation/](innovation/) · [data pipeline](docs/pipeline/data_pipeline.png) · [presentation](docs/presentation/) |

## Problem Statement
At peak hours in Kigali, some buses are packed and riders are left waiting at the stop for the next one, while other buses on other routes or at other hours run half empty. Bus operators and the regulator (RURA) do not have a simple view of **which route, at which hour, is overloaded**. Passenger data exists (Tap&Go card taps, GoMetro surveys), but it is either confidential or used only for fares. Without that view, operators cannot move or add buses where they are really needed.

## Objectives
**Main objective:**
Build an Oracle PL/SQL database that records passengers getting on and off Kigali buses at every stop, calculates how many are on board, and flags any trip that goes over the bus's capacity.

**Specific objectives:**
1. Model the Kigali bus network (routes, stops, trips, stop order, frequencies) in normalised (3NF) Oracle tables, using the real Kigali GTFS data.
2. Record on/off passenger counts per stop and calculate the on-board load with PL/SQL functions.
3. Automatically raise an overload alert with a trigger whenever the load is higher than the bus capacity.
4. Produce a peak-demand report (PL/SQL procedure with an explicit cursor) of the most overcrowded routes and hours, and where an extra bus is needed (a nightly scheduled job is future work).
5. Audit every change to the passenger counts and block changes outside allowed rules (Phase VI).
6. Show the results live in a Power BI heatmap connected to the Oracle database.

## Data Source
| Source | What it gives | Size | Licence / notes |
|---|---|---|---|
| **Kigali GTFS** (Digital Transport for Africa; data collected by GoMetro for the World Bank / GFDRR, 2019) [gitlab.com/digitaltransport/data/africa/kigali](https://gitlab.com/digitaltransport/data/africa/kigali) | Real Kigali routes, stops (with GPS), trips, stop order and times, frequencies, fares | 55 routes · 2,607 stops · 2,608 stop times · 220 trips | No licence stated; openly published for research. No personal data. Kept unedited in [`data/raw/`](data/raw/). Details: [dataset card](data/dataset_card.md) |
| **My own passenger count survey**: route 101 (Remera ↔ Town), peak and off-peak | People getting **on** and **off** at each stop, bus capacity | One row per stop per trip | Collected by me (Phase 0 §4 allows "collect your own with a survey"). Counts only, no personal data. See [`data/survey/`](data/survey/) |

Why a survey: Kigali bus passenger counts are not public (the GoMetro survey data is confidential and Tap&Go data is not published), so the project counts passengers on a real route itself. **The counts loaded now are simulated test data** (see [data/survey/README.md](data/survey/README.md)); the real ride replaces them.

## Innovation
**Option: Analytics dashboard. Tool: Microsoft Power BI Desktop**, connected to the Oracle PDB (Import mode + Refresh).

- **What it does:** 3 pages: **Network** (routes, trips, stops, operators, GPS map of stops), **Overcrowding heatmap** (route × hour, green = space, red = over capacity) and **Alerts and load profile** (passengers on board along the trip vs capacity, open overload alerts).
- **How it stays secure:** Power BI logs in as `SMARTTEGA_VIEWER`, which can only `SELECT` the 5 views. It cannot change data or get around the triggers; all business rules stay in PL/SQL.
- **Where:** [innovation/README.md](innovation/README.md) (how to connect, how to run, every visual explained) · [innovation/powerbi/](innovation/powerbi/) · [screenshots](innovation/screenshots/)
- **Changed from Phase 0?** No. Phase 0 named a Power BI heatmap; that is what was built.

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

## How to Run (in order)
Run every script in **SQL Developer / VS Code (SQL Developer extension)** or SQL*Plus. Passwords are shown as `<your_password>`.

| Step | Connect as | Scripts |
|---|---|---|
| 1. Create the PDB | `SYS AS SYSDBA` (CDB) | `database/setup/01_create_pdb.sql` |
| 2. Admin user, tablespaces, archive log, verify | `SYS AS SYSDBA` | `database/setup/02_create_user.sql` → `03_tablespaces.sql` → `04_archive_log.sql` → `05_verify.sql` |
| 3. Tables, constraints, indexes, views | `gasana_admin` @ PDB | `database/ddl/01_create_tables.sql` → `02_constraints.sql` → `03_indexes.sql` → `04_views.sql` |
| 4. Load the GTFS data | `gasana_admin` | copy `data/raw/kigali_gtfs/*.txt` to Oracle's load folder (see script header) → `database/dml/05_staging_load.sql` → `06_clean.sql` → `07_load_tables.sql` |
| 5. Phase IV tests | `gasana_admin` | `database/tests/08_constraint_tests.sql` → `09_cascade_tests.sql` → `10_validation.sql` · `queries/phase4_test_queries.sql` |
| 6. PL/SQL | `gasana_admin` | `plsql/packages/01_pkg_smart_tega_spec.sql` → `plsql/functions/02…05` → `plsql/procedures/06…07` → `plsql/packages/08_pkg_smart_tega_body.sql` → `plsql/analytics/A1…A5` |
| 7. Triggers and audit | `gasana_admin` | `plsql/triggers/01_holidays_table.sql` → `02` → `03` → `04` → `05` → `06` |
| 8. Security | `gasana_admin` | `plsql/security/01_prc_search_stops.sql` → `02_roles_and_users.sql` |
| 9. Survey counts (**weekend only**, the rule blocks weekdays) | `gasana_admin` | copy the survey CSV to the load folder as `route101_counts.csv` → `database/dml/07b_load_survey.sql` |
| 10. Tests | `gasana_admin` | `tests/00_compile_check.sql` → `01` → `02` → `03` → `04_test_phase6_rule.sql` → `05_test_security.sql` (results: [tests/test_results.md](tests/test_results.md)) |
| 11. Audit queries, trace | `gasana_admin` | `queries/phase6_audit_queries.sql` · `trace/` (TKPROF) |
| 12. Dashboard | — | open `innovation/powerbi/SmartTega_dashboard.pbix` → Refresh (see [innovation/README.md](innovation/README.md)) |

## PL/SQL, Triggers and Security
| Object | What it does |
|---|---|
| `fn_bus_capacity` | Capacity (seated + standing) of the bus used on a counted trip |
| `fn_stop_on_trip` | Checks that a stop really belongs to the trip (stop order) |
| `fn_bus_load` | Passengers on board after a stop = previous load + boardings − alightings |
| `fn_occupancy_pct` | Load ÷ capacity × 100, used by the views and the dashboard |
| `prc_start_count_trip` | Opens a new counting sheet (COUNT_TRIP) for a GTFS trip |
| `prc_record_count` | Saves one stop's on/off counts after validation; custom exceptions for wrong stop or negative load |
| `pkg_smart_tega` | Groups the above + `load_survey_sheet` (BULK COLLECT / FORALL) and `peak_report` (explicit cursor ranking the most overcrowded route × hour) |
| Analytics A1–A5 | Window functions: RANK, DENSE_RANK, LAG, running totals |
| `trg_passenger_count_compound` | Compound trigger: checks the rule, writes the audit row, and raises an `OVERLOAD_ALERT` when load > capacity |
| `trg_count_trip_rule`, `trg_bus_type_rule`, `trg_overload_alert_rule`, `trg_holidays_rule` | Block INSERT/UPDATE/DELETE on **weekdays and public holidays** (`fn_is_restricted_day`, `HOLIDAYS` table) |
| `pkg_audit` | Writes every attempt, allowed or **denied**, to `AUDIT_LOG` (autonomous transaction, so denied attempts are kept) |
| Security | `SMARTTEGA_VIEWER` (SELECT on 5 views only), clerk role, `prc_search_stops` with **bind variables** (SQL injection fails), TKPROF trace in `trace/` |

Full details: [plsql/README.md](plsql/README.md) · [Phase VI report](docs/phase6_report.pdf)

## Data Pipeline
![Data pipeline](docs/pipeline/data_pipeline.png)

Kigali GTFS feed → download to `data/raw/` → quality check ([dataset card](data/dataset_card.md)) → PDB setup → staging (STG_* external tables) → cleaning (CLEANING_LOG) → 3NF core tables → survey load → PL/SQL functions, procedures and package → triggers and audit log → 5 read-only views → Power BI dashboard (heatmap, alerts).

## Challenges
| Challenge | How I solved it |
|---|---|
| No public passenger counts for Kigali buses | Designed my own route 101 survey; the pipeline is tested with **clearly labelled simulated counts** until the real ride is done |
| Dirty GTFS data: "Unknown" stop names, the same stop copied many times, Windows line ends | Staging tables read everything as text; `06_clean.sql` trims, merges stop copies by GPS, and logs every fix in CLEANING_LOG |
| Oracle cannot read a folder with spaces in its path | Copied the files to Oracle's own load folder before loading; same fix for TKPROF |
| A trigger cannot read the table it is changing (mutating table) | Used a **compound trigger** that collects rows and checks the load only at the end |
| The weekday rule blocked my own Phase V tests | Gave the tests a weekend date and added a test clock (`pkg_rule_clock`) only the admin can use |
| Power BI DirectQuery failed with Oracle | Switched to Import mode + Refresh, still through the read-only viewer user |

## Future Work
- Do the **real route 101 survey** (peak and off-peak, several days) and replace the simulated counts.
- Use **Tap&Go card data** (if RURA shares it) to count every route automatically instead of by hand.
- Add a **nightly DBMS_SCHEDULER job** that runs `peak_report` and emails the operators.
- Predict overcrowding by hour with analytic SQL / machine learning, so buses are added **before** stops overflow.
- Publish the dashboard to Power BI Service with scheduled refresh for operators and RURA.

## Repository Structure
```
data/raw/            raw Kigali GTFS, unedited
data/survey/         my passenger count survey (sheet, method, counts)
docs/research/       research log
docs/proposal/       project proposal
docs/presentation/   Phase 0 and final presentations
docs/pipeline/       data pipeline diagram (Phase VII)
docs/phase6_report.pdf  Phase VI report
docs/business_process/  Phase I BPMN diagram and explanation
docs/design/         normalization, ERD, data dictionary (Phase II, updated in Phase IV)
database/setup/      PDB, user, tablespaces (Phase III)
database/ddl/ dml/ tests/   tables, loading, tests (Phase IV)
plsql/               functions, procedures, packages, analytics, triggers, security (Phases V–VI)
tests/               PL/SQL test scripts and results
trace/               TKPROF output
queries/             test and audit log queries
innovation/          Power BI dashboard, README, screenshots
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
