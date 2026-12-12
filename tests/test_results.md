# Phase V – Recorded Test Results

**Student:** NDAMUKUNDA Gasana Elie · **ID:** 20251SEN096 · **Group:** C
**Project:** Smart-Tega: Bus Overcrowding and Peak-Demand Monitor
**PDB:** `c_20251sen096_gasana_stega_db` · **User:** `GASANA_ADMIN` · **Run on:** 2026-12-12

Every test script adds its own test rows, prints `EXPECTED` next to `ACTUAL`, and ends with `ROLLBACK`.
The last query of each script shows `TEST_ROWS_LEFT = 0`, so no test data stays in the database.
Screenshots of each run are in `screenshots/phase5_tests_*.png`.

| Script | Tests | Result |
|---|---|---|
| `00_compile_check.sql` | 8 objects VALID, 0 compile errors | **PASS** |
| `01_test_functions.sql` | 16 | **16 PASS, 0 FAIL** |
| `02_test_procedures.sql` | 16 | **16 PASS, 0 FAIL** |
| `03_test_package_transactions.sql` | 13 | **13 PASS, 0 FAIL** |
| **Total** | **45** | **45 PASS** |

## 01 – Functions
Test data: a 70-place bus (30 seated + 40 standing), 5 people on board at the start, then stop 1: 50 on, stop 2: 30 on, stop 3: 12 off.

| Test | Type | What | Expected | Actual | Result |
|---|---|---|---|---|---|
| F01 | normal | `fn_bus_capacity`: 30 seated + 40 standing | 70 | 70 | PASS |
| F02 | invalid | `fn_bus_capacity`: counted trip 1 missing | ORA-20001 | ORA-20001 | PASS |
| F03 | normal | `fn_stop_on_trip`: stop 3 of 13 | Y | Y | PASS |
| F04 | edge | `fn_stop_on_trip`: last stop 13 | Y | Y | PASS |
| F05 | edge | `fn_stop_on_trip`: stop 14, one past the end | N | N | PASS |
| F06 | invalid | `fn_stop_on_trip`: counted trip 1 missing | ORA-20001 | ORA-20001 | PASS |
| F07 | edge | `fn_bus_load`: before stop 1 = start load | 5 | 5 | PASS |
| F08 | normal | `fn_bus_load`: after stop 2 (5 + 50 + 30) | 85 | 85 | PASS |
| F09 | normal | `fn_bus_load`: after stop 3 (85 − 12) | 73 | 73 | PASS |
| F10 | invalid | `fn_bus_load`: counted trip 1 missing | ORA-20001 | ORA-20001 | PASS |
| F11 | normal | `fn_occupancy_pct`: 85 on a 70-place bus | 121.4 | 121.4 | PASS |
| F12 | edge | `fn_occupancy_pct`: exactly full, 70/70 | 100 | 100 | PASS |
| F13 | edge | `fn_occupancy_pct`: empty bus, 0/70 | 0 | 0 | PASS |
| F14 | invalid | `fn_occupancy_pct`: capacity 0 | ORA-20007 | ORA-20007 | PASS |
| F15 | invalid | `fn_occupancy_pct`: load −1 | ORA-20003 | ORA-20003 | PASS |
| F16 | invalid | store 99 off when 85 on board: refused by the Phase VI compound trigger | ORA-20003 | ORA-20003 | PASS |

## 02 – Procedures
| Test | Type | What | Expected | Actual | Result |
|---|---|---|---|---|---|
| P01 | normal | `prc_start_count_trip`: OUT gives a new id | id given | id given | PASS |
| P02 | edge | start a trip with 0 people on board | id given | id given | PASS |
| P03 | invalid | same sheet 9998 again | ORA-20008 | ORA-20008 | PASS |
| P04 | invalid | unknown bus type | ORA-20005 | ORA-20005 | PASS |
| P05 | invalid | GTFS trip 1 does not exist | ORA-20009 | ORA-20009 | PASS |
| P06 | invalid | −2 people on board at the start | ORA-20004 | ORA-20004 | PASS |
| P07 | normal | `prc_record_count` stop 1: 5 + 50 on → load / % | 55 / 78.6 | 55 / 78.6 | PASS |
| P08 | normal | stop 2: IN OUT load reused, 30 on | 85 / 121.4 | 85 / 121.4 | PASS |
| P09 | normal | stop 3: load NULL so it is calculated, 12 off | 73 / 104.3 | 73 / 104.3 | PASS |
| P10 | edge | stop 4: nobody on or off | 73 / 104.3 | 73 / 104.3 | PASS |
| P11 | edge | last stop 13: everybody gets off | 0 / 0 | 0 / 0 | PASS |
| P12 | invalid | stop 14 is not on this 13-stop trip | ORA-20002 | ORA-20002 | PASS |
| P13 | invalid | stop 5: 99 off when 73 on board | ORA-20003 | ORA-20003 | PASS |
| P14 | invalid | stop 3 counted twice | ORA-20008 | ORA-20008 | PASS |
| P15 | invalid | stop 5: −1 people got on | ORA-20004 | ORA-20004 | PASS |
| P16 | invalid | counted trip 1 does not exist | ORA-20001 | ORA-20001 | PASS |

## 03 – Package and transactions
Test sheets: **501** is good (route 101 towards town, 14 stops). **502** is bad: at stop 3, 20 people get off when only 4 are on board.

| Test | Type | What | Expected | Actual | Result |
|---|---|---|---|---|---|
| K01 | normal | `load_survey_sheet(501)`: rows saved by FORALL | 14 | 14 | PASS |
| K02 | normal | sheet 501: OUT counted trip id | id given | id given | PASS |
| K03 | normal | load after stop 6 (4 + 12×4 + 1 + 1) | 54 | 54 | PASS |
| K04 | invalid | sheet 502 fails at stop 3 (negative load) | ORA-20003 | ORA-20003 | PASS |
| **K05** | **rollback** | **tables unchanged after the failed sheet** | **unchanged** | **unchanged** | **PASS** |
| K06 | invalid | sheet 501 loaded a second time | ORA-20008 | ORA-20008 | PASS |
| K07 | invalid | sheet 777 is not in staging | ORA-20006 | ORA-20006 | PASS |
| K08 | normal | `peak_report` for December: rows shown | 1 | 1 | PASS |
| K09 | edge | peak report for one day, top 1 | 1 | 1 | PASS |
| K10 | edge | peak report with no counts in the dates | 0 | 0 | PASS |
| K11 | invalid | peak report: dates the wrong way round | ORA-20009 | ORA-20009 | PASS |
| K12 | invalid | peak report: top 0 | ORA-20009 | ORA-20009 | PASS |
| K13 | invalid | call the private `fn_advice` from outside the package | ORA-6550 | ORA-6550 | PASS |

**Transaction proof (K05):** before sheet 502 the survey tables held *trips 1, counts 14, bus 1*, and after it failed they still held *trips 1, counts 14, bus 1*. The trip header and stops 1–2 of sheet 502 had already been inserted when stop 3 failed, and `ROLLBACK TO sp_sheet` removed them. A sheet is saved completely or not at all.

**Peak report output on the test data:**
```
RANK  ROUTE  HOUR   TRIPS  PEAK LOAD  PEAK %   FULLEST AFTER STOP        ADVICE
1     101    07:00  1      54         138.5 %  rwandex stop              ADD A BUS
```

## Note after Phase VI
Since Phase VI, changes are refused on weekdays and public holidays. Tests 01–03 therefore start with `pkg_rule_clock.set_test_date(DATE '2026-12-19')` (a Saturday) and clear it at the end. Their audit rows are marked `[TEST DATE 2026-12-19]`.
Test F16 now checks that the compound trigger refuses a negative load **before it is stored**. `fn_bus_load` keeps its own check as a second line of defence.
