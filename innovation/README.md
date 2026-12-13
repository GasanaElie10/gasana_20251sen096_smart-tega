# Innovation: Smart-Tega Power BI Dashboard

A 3-page **Power BI Desktop** dashboard that reads the Smart-Tega Oracle PDB
`c_20251sen096_gasana_stega_db` and shows where Kigali buses are overcrowded.

| | |
|---|---|
| Tool | Microsoft Power BI Desktop (Microsoft Store version) |
| File | `powerbi/SmartTega_dashboard.pbix` |
| Theme | `powerbi/smart_tega_theme.json` |
| Page backgrounds | `powerbi/backgrounds/page1.png`, `page2.png`, `page3.png` |
| Data source | Oracle database, 5 views owned by `GASANA_ADMIN` |
| Login used | `SMARTTEGA_VIEWER` (read-only) |
| Mode | Import + **Refresh** (each refresh re-reads the PDB) |

## Why it is innovative

The PL/SQL layer does all the work: it computes the load after every stop,
raises overload alerts through triggers, and blocks weekday changes.
The dashboard turns those results into a picture that a planner can read
in seconds: **which route, which hour, and which stop is over capacity**.

## How it stays secure

- Power BI logs in as **SMARTTEGA_VIEWER**, not as the admin.
- That user can only `SELECT` the 5 views (see `plsql/security/02_roles_and_users.sql`).
  In the Navigator it sees **only the 5 views and none of the tables**
  (screenshot `screenshots/01_navigator_viewer_sees_only_5_views.png`).
- The dashboard cannot insert, update or delete data, read the audit log,
  or get around the weekday/holiday triggers.
- No password is stored in this repository. Enter it when Power BI asks.

## How to run it

1. Install **Power BI Desktop** from the Microsoft Store (free).
2. Make sure the Oracle PDB is open and the scripts from `database/` and `plsql/` have been run.
3. Open `powerbi/SmartTega_dashboard.pbix`.
4. Click **Home → Refresh**. If asked for credentials:
   - Server: `localhost:1521/c_20251sen096_gasana_stega_db`
   - **Database** tab, user `SMARTTEGA_VIEWER`, password `<your_password>`
5. Use the dropdowns on each page to filter.

## What each page shows

### Page 1: Network (works with the GTFS data)

| Visual | Reads | Why it is there |
|---|---|---|
| Card **Routes** | distinct `VW_ROUTE_SUMMARY.ROUTE_ID` | size of the network (55) |
| Card **Trips per day** | sum `VW_ROUTE_SUMMARY.TRIPS` | scheduled service (220) |
| Card **Stops served** | distinct `VW_ROUTE_STOPS.STOP_NAME` | coverage (380) |
| Card **Operators** | distinct `VW_ROUTE_SUMMARY.OPERATOR` | KBS, RFTC, Royal Express (3) |
| Dropdown **Operator** | `OPERATOR` | filter the page by company |
| Dropdown **Route on map** | `ROUTE_NAME` | show one route on the map, such as 101 |
| Bar chart **Trips per day by route** | `ROUTE_NAME`, sum `TRIPS` | busiest routes first |
| Scatter **Stop positions (GPS)** | avg `LONGITUDE` (X), avg `LATITUDE` (Y), `STOP_NAME`, colour = `OPERATOR` | a map of Kigali drawn from real coordinates |

### Page 2: Overcrowding heatmap (needs route 101 counts)

| Visual | Reads | Why it is there |
|---|---|---|
| 4 cards | `VW_ROUTE_HOUR_LOAD`: counted rides, average occupancy %, highest load, stops over capacity | the headline numbers |
| Dropdowns **Route**, **Direction** | `ROUTE_ID`, `DIRECTION_ID` | filters |
| **Heatmap** matrix | rows `ROUTE_ID`, columns `HOUR_OF_DAY`, value avg `AVG_OCCUPANCY_PCT` | colour scale: **green 0 % → amber 85 % → red 120 %**; red cells mean add a bus at that hour |
| Column chart | occupancy % by hour | the peak hours at a glance |

### Page 3: Alerts and load profile (needs route 101 counts)

| Visual | Reads | Why it is there |
|---|---|---|
| 4 cards | open alerts, worst overload, counted trips, passengers counted | the headline numbers |
| Dropdowns **Survey sheet**, **Count date** | `VW_STOP_LOAD` | pick one counted trip |
| Line chart **Load profile** | `STOP_SEQUENCE` → avg `LOAD_AFTER_STOP` and avg `CAPACITY` | where on the trip the bus fills up and empties; when the load line is above the capacity line, the bus is over capacity |
| Table **Open overload alerts** | `VW_OPEN_OVERLOAD_ALERTS` | the alerts the trigger raised, with `OVER_BY` |

Pages 2 and 3 currently show **simulated test counts** (4 trips, labelled SIMULATED). They stay empty until passenger counts are loaded
(`database/dml/07b_load_survey.sql`). Click **Refresh** after loading.

## How to change it live (practice)

- **Change a colour:** select a visual → Format visual → change the colour.
- **Add a filter:** drag a field (for example `OPERATOR`) into *Filters on this page*.
- **Change a total:** under Fields, click the ⌄ next to a field and choose Sum, Average or Count (Distinct).
- **Show new data:** insert counts in Oracle (on a weekend), then click **Refresh**.

## Screenshots

- `screenshots/01_navigator_viewer_sees_only_5_views.png`: the viewer sees only the 5 views
- `screenshots/02_page1_network_live.png`: page 1 live from the PDB
