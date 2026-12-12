# Phase V – PL/SQL Development: Design Answers

| | |
|---|---|
| **Student** | NDAMUKUNDA Gasana Elie |
| **Student ID** | 20251SEN096 |
| **Group** | C |
| **Project** | Smart-Tega: Bus Overcrowding and Peak-Demand Monitor |
| **PDB** | `c_20251sen096_gasana_stega_db` (user `GASANA_ADMIN`) |

These answers were written **before** the code. Each script in this folder follows them.

---

## The objects I will build (run order)

| # | Script | Object | Type | Job in the project |
|---|---|---|---|---|
| 01 | `packages/01_pkg_smart_tega_spec.sql` | `pkg_smart_tega` (spec) | Package spec | Shared constants, user-defined exceptions, public procedures |
| 02 | `functions/02_fn_bus_capacity.sql` | `fn_bus_capacity` | Function: **lookup** | Total places on the bus of a counted trip (seated + standing) |
| 03 | `functions/03_fn_stop_on_trip.sql` | `fn_stop_on_trip` | Function: **validation** | Returns `Y` if a stop sequence really belongs to the trip, otherwise `N` |
| 04 | `functions/04_fn_bus_load.sql` | `fn_bus_load` | Function: **calculation** | People on board after a stop = start load + all boardings − all alightings up to that stop |
| 05 | `functions/05_fn_occupancy_pct.sql` | `fn_occupancy_pct` | Function: **calculation** | Load ÷ capacity × 100 |
| 06 | `procedures/06_prc_start_count_trip.sql` | `prc_start_count_trip` | Procedure | Opens a counted trip from the header of a counting sheet; returns the new id (**OUT**) |
| 07 | `procedures/07_prc_record_count.sql` | `prc_record_count` | Procedure | Saves one stop's ON/OFF; takes the current load and gives back the new load (**IN OUT**) and the occupancy (**OUT**) |
| 08 | `packages/08_pkg_smart_tega_body.sql` | `pkg_smart_tega` (body) | Package body | `load_survey_sheet` (BULK COLLECT + FORALL, one transaction per sheet), `peak_report` (explicit cursor), and **private** helpers |

Analyses with window functions are in `plsql/analytics/`. Tests and their recorded results are in `tests/`.

---

## 1. Which business problem does each subprogram solve, and why does the logic live in the database?

| Subprogram | Business problem it solves |
|---|---|
| `fn_bus_capacity` | An overload can only be judged against the real size of the bus that was counted: a coaster is not a big bus. |
| `fn_stop_on_trip` | Stops a count being saved at a stop the bus never passes, e.g. stop 20 on a 13-stop trip. |
| `fn_bus_load` | The manager needs to know **how many people were on board** after each stop, not just who got on and off. |
| `fn_occupancy_pct` | Turns the load into one number the manager understands: 116% means the bus is 16% over capacity. |
| `prc_start_count_trip` | Records who/what/when of a counted trip (trip, bus type, date, start time, weather, sheet number) once, so every stop count refers to it. |
| `prc_record_count` | Saves one stop safely: the stop must be on the trip and the load can never become negative. |
| `pkg_smart_tega.load_survey_sheet` | Loads a whole counting sheet in one go, and **all or nothing**: half a trip would give wrong loads. |
| `pkg_smart_tega.peak_report` | Answers the main question of the project: **which route and which hour are the most overcrowded, and where is an extra bus needed?** |

**Why in the database and not in an application:**
- **One set of rules for every tool.** Counts can arrive from SQL Developer, from the survey loader, and later from a dashboard or app. If the rules lived in one application, the other tools could skip them. In the database, nobody can save a count at a wrong stop or with a negative load.
- **The data is already there.** The load is a running total over many rows; calculating it next to the data avoids sending every row to an application.
- **Security.** A data-entry user can be given `EXECUTE` on the procedures only, without direct `INSERT` rights on the tables.

## 2. How will the code keep working if a column's type or size changes?

- Every parameter and variable that holds a column value is declared with **`%TYPE`**, e.g. `p_boardings IN passenger_count.boardings%TYPE`. If `boardings` grows from `NUMBER(3)` to `NUMBER(4)`, the code follows automatically after recompiling.
- Whole rows are read into **`%ROWTYPE`** records, and the bulk load uses collections of `%ROWTYPE`, so a new column does not break them.
- `INSERT` statements always **name their columns**, so adding a column to a table does not shift the values.
- Oracle marks dependent code `INVALID` when a table changes and recompiles it on the next call; test 00 in `tests/` lists every object and its status to prove this.

## 3. Which values might change, and how will I avoid writing them into the code?

| Value | Where it lives instead of in the code |
|---|---|
| Overload limit (**100 %**) | Constant `pkg_smart_tega.c_overload_pct` |
| "Nearly full" warning level (**85 %**) | Constant `pkg_smart_tega.c_warning_pct` |
| Number of routes/hours in the report (**top 5**) | Parameter `p_top_n` with default `pkg_smart_tega.c_default_top_n` |
| My error numbers (**−20001 … −20006**) | Named constants in the package spec, used by every subprogram |
| Bus capacities | **Data**, in the `BUS_TYPE` table, never in code |
| Weather values, allowed ranges | **CHECK constraints** from Phase IV, not repeated in code |

If the transport authority changes the rule, e.g. "warn at 90 %", only one constant changes.

## 4. Which Oracle errors can each subprogram raise, and what does the user see?

User-defined exceptions, declared once in the package spec:

| Exception | Code | Message the user sees |
|---|---|---|
| `e_count_trip_not_found` | −20001 | `Counted trip <id> does not exist.` |
| `e_stop_not_on_trip` | −20002 | `Stop <n> is not on trip <trip_id> (this trip has <k> stops).` |
| `e_negative_load` | −20003 | `Only <load> people on board at stop <n>, but <x> got off. Check the count.` |
| `e_bad_count` | −20004 | `Boardings and alightings must be 0 or more.` |
| `e_unknown_bus_type` | −20005 | `Bus type <name> is not in BUS_TYPE.` |
| `e_sheet_not_found` | −20006 | `Sheet <n> has no rows in the survey staging table.` |
| `e_bad_capacity` | −20007 | `Bus capacity must be more than 0 (got <x>).` (prevents a division by zero) |
| `e_already_recorded` | −20008 | `Sheet <n> was already loaded.` / `Stop <n> of this trip was already counted.` |
| `e_bad_parameter` | −20009 | `Date from must not be after date to.` / `Top N must be 1 or more.` |
| (unexpected) | −20000 | `<subprogram name>: <Oracle's own message>` |

Oracle (predefined) errors I expect and translate:

| Subprogram | Oracle error | Turned into |
|---|---|---|
| `fn_bus_capacity`, `fn_stop_on_trip`, `fn_bus_load` | `NO_DATA_FOUND` | −20001 counted trip does not exist |
| `prc_start_count_trip` | `DUP_VAL_ON_INDEX` (sheet already used) | −20008 `Sheet <n> was already loaded.` |
| `prc_start_count_trip` | `NO_DATA_FOUND` on bus type | −20005 |
| `prc_record_count` | `DUP_VAL_ON_INDEX` (stop already counted) | −20008 `Stop <n> of this trip was already counted.` |
| all | `VALUE_ERROR` (number too big) | `A value is too large for its column.` |
| all | `OTHERS` | −20000: the message is kept and re-raised with the subprogram name added, never hidden |

Every subprogram has an `EXCEPTION` section. A private helper in the package body builds these messages so they look the same everywhere.

## 5. Where does each COMMIT happen?

**Rule: no subprogram commits. The program that calls it commits.**

- `prc_start_count_trip` and `prc_record_count` are small steps of one bigger job: recording a counted trip = 1 start + 13 stop counts. If they committed by themselves, a failure at stop 9 would leave a half trip saved with wrong loads. The caller decides when the whole trip is complete and commits once.
- `load_survey_sheet` sets a **`SAVEPOINT`** at the start. If any row fails, it does **`ROLLBACK TO`** that savepoint, so nothing from that sheet stays, then raises the error. The caller then commits the sheets that worked or rolls back.
- `peak_report` only reads data, so it never commits.
- Test scripts end with `ROLLBACK`, so test data never stays in the database. One test proves that a sheet failing part-way leaves the tables exactly as before.

## 6. What does each window-function result tell the business?

| Analysis (`plsql/analytics/`) | Window function | What it tells me | Decision it supports |
|---|---|---|---|
| A1: most overcrowded route-hours | `RANK() OVER (ORDER BY max occupancy DESC)` | Which route at which hour has the highest load | **Add a bus** on the top-ranked route and hour |
| A2: where the crowd builds up | `LAG(load) OVER (PARTITION BY trip ORDER BY stop_sequence)` | How many more people are on board than at the previous stop | Put an **extra pick-up** or a **short-turn bus** at the stops where the load jumps |
| A3: load profile along a trip | `SUM(boardings − alightings) OVER (… ORDER BY stop_sequence)` (running total) | The load after every stop, from start to end | Shows where on the route the bus is fullest: the section that needs more capacity |
| A4: busiest stops in the network (GTFS) | `DENSE_RANK() OVER (PARTITION BY operator ORDER BY trips DESC)` | For each operator, the stops served by the most trips | Where to **count first**, and where shelters and staff matter most |

A4 uses the GTFS data, so it already has results. A1–A3 use the route 101 counts, and show real results once the survey is loaded.

## 7. How will I prove every object compiled without errors?

- Each script ends with `SHOW ERRORS` for its object.
- `tests/00_compile_check.sql` lists every function, procedure and package from `USER_OBJECTS` with `STATUS = VALID`, and counts the rows in `USER_ERRORS`. The expected result is **0 errors** and **0 invalid objects**.
- A screenshot of this check, with the PDB name visible, is saved in `screenshots/`.

## 8. Naming convention

| Object | Rule | Example |
|---|---|---|
| Function | `fn_<what it returns>` | `fn_bus_load` |
| Procedure | `prc_<verb>_<thing>` | `prc_record_count` |
| Package | `pkg_<system>` | `pkg_smart_tega` |
| Cursor | `cur_<what it reads>` | `cur_route_hours` |
| Exception | `e_<problem>` | `e_negative_load` |
| Parameter | `p_<name>` | `p_count_trip_id` |
| Local variable | `v_<name>` | `v_capacity` |
| Constant | `c_<name>` | `c_overload_pct` |
| Collection type | `t_<name>_tab` | `t_count_tab` |
| Script file | `<run order>_<object>.sql` | `07_prc_record_count.sql` |

**Why it matters:** a reader can tell what any name is at a glance (`p_` came in, `v_` lives inside, `c_` never changes). It also prevents a real bug: a parameter called `stop_sequence` would be confused with the column `stop_sequence` inside SQL, so the `WHERE` clause would compare the column with itself and match every row. With the `p_` prefix, that cannot happen.
