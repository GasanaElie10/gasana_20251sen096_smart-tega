# Phase V – Window-Function Analyses

**Student:** NDAMUKUNDA Gasana Elie · **ID:** 20251SEN096 · **Group:** C
**Project:** Smart-Tega: Bus Overcrowding and Peak-Demand Monitor

| File | Window function | Business question | Data |
|---|---|---|---|
| `A1_rank_overcrowded_route_hours.sql` | `RANK()` | Which route, direction and hour has the most overcrowded buses? | my route 101 counts |
| `A2_lag_load_change_per_stop.sql` | `LAG()` | At which stops does the crowd build up? | my route 101 counts |
| `A3_running_load_profile.sql` | `SUM() OVER` (running total) | How full is the bus after every stop, from first to last? | my route 101 counts |
| `A4_dense_rank_busiest_stops.sql` | `DENSE_RANK()` + `PARTITION BY` | For each operator, which stops get the most buses per day? | GTFS timetable |
| `A5_lag_slowest_segments_route101.sql` | `LAG()` + `RANK()` | Which sections of route 101 take the longest? | GTFS timetable |

A4 and A5 use the GTFS data that is already loaded. A1–A3 use the passenger counts, so they return rows once the route 101 survey is loaded.

## Results and what they mean

### A4 – Busiest stops per operator (GTFS, weekdays)
| Operator | Rank 1 stop | Buses per day |
|---|---|---|
| RFTC | ku ryanyuma | 189 |
| KBS | 15 bus stop | 46 |
| Royal Express | (unnamed) | 39 |

RFTC's top three stops (ku ryanyuma 189, kimironko 148, Nyabugogo 137) receive about four times as many buses as the busiest stops of the other operators. **Decision:** these are the first places to count passengers and to check that there is enough boarding space.

### A5 – Slowest sections of route 101 (GTFS)
- **Towards town (direction 1):** the first three sections after Remera bus park take **4.7 minutes each**, the longest on the route.
- **Back to Remera (direction 0):** *prince house → Remera bus park* takes **4.5 minutes**, then *Mironko stop → rwandex stop* **4.0 minutes**.

**Decision:** passengers stay on board longest in these sections. If A3 shows that the bus is over capacity in the same sections after the survey, that is where a short-turn bus helps most.

### A1–A3 – Overcrowding (checked on test data until the survey is loaded)
With a test sheet (a 39-place coaster, 4 on board at the start, 12 boarding at each of the first 4 stops):
- **A1:** route 101 towards town at 07:00 ranks first, with a peak of **138.5 %** and an average of 90.7 %.
- **A2:** the load jumps by **+12** at each of stops 1–4, so those are the stops where the crowd builds up.
- **A3:** the bus is **OVER CAPACITY from stop 3 to stop 8**, and back under capacity from stop 9.

The test data was rolled back. The real results will come from the route 101 counting sheets.
