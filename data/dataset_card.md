# Dataset Card: Kigali GTFS

Phase II, Tasks 1–2 · Smart-Tega: Bus Overcrowding and Peak-Demand Monitor
NDAMUKUNDA Gasana Elie · 20251SEN096 · Group C

## 1. Description

| Item | Value |
|---|---|
| **Name** | Kigali GTFS (General Transit Feed Specification) |
| **Publisher** | Digital Transport for Africa (DT4A) |
| **Collected by** | GoMetro, for the World Bank / GFDRR project *Urban Transport Mapping for Resilience in Kigali* |
| **Source link** | https://gitlab.com/digitaltransport/data/africa/kigali (file `GTFS Datasets/Kigali_GTFS.zip`) |
| **Licence** | Not stated in the repository. Openly published for research; used here for education only |
| **Format** | ZIP file (757,188 bytes) containing 11 comma-separated text files (`.txt`), UTF-8 |
| **Date collected** | Dry-season survey, 26 Feb – 4 May 2019 (see `raw/SOURCE_README.md`). Service calendar in the feed: 25 Feb 2019 – 25 Feb 2021 |
| **Date downloaded** | 26 Nov 2026 |
| **Stored in** | `data/raw/Kigali_GTFS.zip` (original) and `data/raw/kigali_gtfs/` (unzipped copy). **Never edited** |
| **Personal data** | None. The files describe routes, stops, times and fares only, so nothing needs to be anonymised |

## 2. Size and what one record represents

| File | Records | One record represents |
|---|---:|---|
| `agency.txt` | 3 | A bus operator (KBS, Royal Express, RFTC) |
| `routes.txt` | 55 | A bus route, e.g. *101 – Remera Taxi Park–Sonatubes–Rwandex–CBD* |
| `trips.txt` | 220 | One trip pattern of a route in one direction |
| `stops.txt` | 2,607 | A bus stop on one trip, with name and GPS position |
| `stop_times.txt` | 2,608 | One stop on one trip: its order (`stop_sequence`) and time |
| `frequencies.txt` | 220 | How often a trip runs, e.g. every 1,200 s between 06:00 and 10:00 |
| `calendar.txt` | 2 | Service days: weekdays (service 0) or weekend (service 1) |
| `calendar_dates.txt` | 0 | Exceptions to the calendar (none) |
| `fare_attributes.txt` | 49 | A fare price in RWF |
| `fare_rules.txt` | 62 | Which fare applies to which route |
| `shapes.txt` | 135,640 | One GPS point of the line drawn for a route on a map |

The main files used by the project, `stops.txt` and `stop_times.txt`, each have more than the 500 records the phase requires.

**Main record for this project:** one row of `stop_times.txt` = *one stop on one bus trip*. Example:
`24626201,20:03:01,20:03:01,24626202,2` → trip 24626201 (route 101) reaches stop 24626202 (*chuk*) as its 2nd stop at 20:03:01.

## 3. Data quality report (counts only, nothing fixed)

Measured on the unedited raw files. These problems will be cleaned in Phase IV.

### Missing values
| File.column | Empty values |
|---|---:|
| `agency.agency_url` | 3 of 3 |
| `agency.agency_timezone` | 3 of 3 |
| `routes.route_desc` | 2 of 55 |
| all other columns | 0 |

### Duplicates
| Check | Count |
|---|---:|
| Exact duplicate rows (any file) | 0 |
| Duplicate `stop_id` | 0 |
| Stop records that repeat a name already used by another stop (case ignored, "Unknown" excluded) | 401 (858 named stop records, only 457 different names) |
| Stop records at **exactly** the same GPS position as another stop | 363 |

Each trip has its **own copy** of every stop: 2,607 stops for 2,608 stop times. The same real place (e.g. *chuk*) therefore appears under several `stop_id`s.

### Unknown and inconsistent names
| Check | Count |
|---|---:|
| Stops named `Unknown` | 1,749 of 2,607 (67%) |
| Different spellings of stop names (exact text) | 539 |
| Real places written in more than one way | 82 |
| Stop names in mixed case vs. all lowercase | 333 mixed / 496 lowercase |

Examples of one place written in several ways:
- `sonatube` · `sonatubes` · `sonatubes stop` · `Sonatube` · `SONATUBES` · `Sonatubes`
- `rwandex` · `rwandex stop` · `Rwandex`
- `campkigali` · `camp kigali`
- `Goodyear` · `good year`

### Formatting
| Check | Count |
|---|---:|
| `routes.route_desc` values with a line break inside the text | 14 |
| Times stored as text `HH:MI:SS` (need conversion) | all 2,608 × 2 in `stop_times`, 220 × 2 in `frequencies` |
| Times past 24:00 | 0 |
| Badly formatted times | 0 |
| `arrival_time` equal to `departure_time` | 2,523 of 2,608 |
| Dates stored as text `YYYYMMDD` | 4 (in `calendar`) |

### Links between files (future foreign keys)
| Link | Broken rows |
|---|---:|
| `trips.route_id` → `routes` | 0 |
| `stop_times.trip_id` → `trips` | 0 |
| `stop_times.stop_id` → `stops` | 0 |
| `frequencies.trip_id` → `trips` | 0 |
| `fare_rules.route_id` → `routes` | **9** (routes 110, 120, 121, 122, 210, 307, 323, 405, 407 do not exist in `routes.txt`) |
| Routes with no fare rule | 2 (routes 202, 320) |
| Routes with no trips | 0 |

### Value ranges
| Column | Min | Max |
|---|---|---|
| `stop_lat` | -2.028629 | -1.866812 |
| `stop_lon` | 29.969477 | 30.223816 |
| `fare_attributes.price` (RWF) | 108 | 517 |

All coordinates fall inside the Kigali area; all fares are in RWF.

## 4. Second data source: passenger count survey

The GTFS has **no passenger counts**. Boardings, alightings and bus capacity on route 101 will come from my own survey (Phase 0 §4 allows "collect your own with a survey"). Method and counting sheet: [`survey/README.md`](survey/README.md). The counted data will be added as `survey/route101_counts.csv` and loaded in Phase IV.
