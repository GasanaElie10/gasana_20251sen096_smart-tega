# Passenger Count Survey: Route 101 (Kigali)

> **⚠️ SIMULATED TEST DATA.** The real route 101 ride has not been done yet.
> To test the full pipeline (loader, load calculation, overload trigger, dashboard),
> the file `route101_counts_SIMULATED.csv` holds **simulated** counts for 4 trips on 2026-12-13.
> Every row says `SIMULATED test data - not a real survey` in the `notes` column.
> Stop names left blank where the GTFS name is "Unknown" (not invented).
> When the real survey is done, its counts replace this file and the loader is run again.

Phase 0 §4 of the capstone allows students to *"collect your own with a survey"*.
Public passenger counts for Kigali buses do not exist (the RURA / GoMetro data is confidential),
so this project collects its own boarding and alighting counts on a real Kigali route (method below; current data is simulated, see the note above).

## Why route 101
Route 101 (KBS, Zone I) links Remera bus park and the city centre via Sonatubes, Rwandex and CHUK.
It is a major commuter corridor, so overcrowding at peak hours is likely.

## Method
| Item | Value |
|---|---|
| Route | 101 (`route_id = 101` in the Kigali GTFS) |
| Trips counted | Direction 1, Remera → Down Town, at the **morning peak** (07:00–08:00) · Direction 0, Town → Remera, on the **return trip or off-peak** (11:00–13:00) |
| Stop list | Taken from the GTFS morning trips `24727494` (dir 1) and `24729990` (dir 0), in `stop_sequence` order |
| Recorded per stop | people getting **on**, people getting **off**, time the bus left the stop |
| Recorded per trip | date, start time, bus type, **capacity** (seated + standing, as written inside the bus), people on board at start |
| Personal data | **None**: only counts. No names, faces or phone numbers |

Passengers on board after each stop are **calculated**, not counted:
`load(stop n) = load(stop n-1) + boardings(n) - alightings(n)`.
That calculation is what the database (and later a PL/SQL function) uses to flag overcrowding (`load > capacity`).

## Files
| File | Purpose |
|---|---|
| `route101_counting_sheet.html` | Printable sheet (open in a browser → Ctrl+P) |
| `survey_counts_template.csv` | Empty CSV to type the paper counts into after the trip (one row per stop) |
| `route101_counts_SIMULATED.csv` | **Simulated** test counts (copied to Oracle's load folder as `route101_counts.csv`) |
| `route101_counts.csv` | *(after the real survey)* The typed counts: the raw survey data. Do not edit after typing. Loaded into the database by [`database/dml/07b_load_survey.sql`](../../database/dml/07b_load_survey.sql) |

## Survey log
| Sheet | Date | Direction | Start time | Bus type | Capacity | Notes |
|---|---|---|---|---|---|---|
| 1 | 2026-12-13 | 1 Remera → Down Town | 07:20 | Large bus | 30 + 40 = 70 | SIMULATED, morning peak, max load 82 |
| 2 | 2026-12-13 | 0 Down Town → Remera | 12:10 | Large bus | 70 | SIMULATED, midday, max load 30 |
| 3 | 2026-12-13 | 0 Down Town → Remera | 17:40 | Large bus | 70 | SIMULATED, evening peak, rain, max load 76 |
| 4 | 2026-12-13 | 1 Remera → Down Town | 13:05 | Large bus | 70 | SIMULATED, off-peak, max load 21 |
