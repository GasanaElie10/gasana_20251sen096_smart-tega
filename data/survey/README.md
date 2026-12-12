# Passenger Count Survey: Route 101 (Kigali)

Phase 0 §4 of the capstone allows students to *"collect your own with a survey"*.
Public passenger counts for Kigali buses do not exist (the RURA / GoMetro data is confidential),
so I collected my own boarding and alighting counts on a real Kigali route.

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
| `route101_counts.csv` | *(after the survey)* The typed counts: the raw survey data. Do not edit after typing. Loaded into the database by [`database/dml/07b_load_survey.sql`](../../database/dml/07b_load_survey.sql) |

## Survey log
| Sheet | Date | Direction | Start time | Bus type | Capacity | Notes |
|---|---|---|---|---|---|---|
| 1 | | | | | | |
| 2 | | | | | | |
