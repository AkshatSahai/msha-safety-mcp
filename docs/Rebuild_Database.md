# Rebuilding the MSHA_Safety database

Recreates the local database used in the Coeur Mining case study from the public MSHA files. Every script is safe to re-run.

## Prerequisites
- Windows 10 or 11
- SQL Server 2025 Developer edition (free for non-production use), Basic install: default instance `MSSQLSERVER`, Windows Authentication
- SQL Server Management Studio (SSMS) 22, core components only

## 1. Get the data
From the MSHA Open Government Data portal, download and unzip:
- 13 Mines Data Set (`Mines.txt`)
- 1 Accident Injuries Data Set (`Accidents.txt`)
- 10 Employment/Production Data Set, Quarterly (`MinesProdQuarterly.txt`)

Snapshot used for these results: downloaded 2026-12-07, around 9:45 pm CST.

Place all `.txt` files in `C:\MSHA\raw` and create an empty folder `C:\MSHA\errors`:
```powershell
New-Item -ItemType Directory -Path "C:\MSHA\raw","C:\MSHA\errors" -Force
```

## 2. Run the scripts in SSMS
Connect to `localhost` with Windows Authentication and tick Trust Server Certificate. Open and run (F5) in order:

| Script | What it does | Expected check result |
|---|---|---|
| `sql/01_create_database.sql` | Creates `MSHA_Safety`, SIMPLE recovery, schemas `raw` and `analytics` | 1 row: MSHA_Safety, SIMPLE, analytics, raw |
| `sql/02_load_raw_mines.sql` | Loads `raw.Mines` | 92,144 rows, 0 missing |
| `sql/03_load_raw_accidents.sql` | Loads `raw.Accidents` | 276,163 rows, 0 missing |
| `sql/04_load_raw_quarterly.sql` | Loads `raw.MinesProdQuarterly` | 2,784,650 rows; 13,024,995,944 total hours |
| `sql/05_build_analytics_tables.sql` | Builds clean, typed `analytics.Mines`, `analytics.Accidents`, `analytics.QuarterlyHours` | All conversion checks 0; row counts equal raw |

Counts apply to the 2026-12-07 snapshot; a newer download will differ.

## Why the load settings look the way they do
- **No CSV mode.** MSHA does not escape double quotes inside text (522 Mines rows, 14,535 Accidents rows), which makes SQL Server's CSV parser fail. Every line splits into exactly the right number of fields on the pipe, so the files are loaded as plain pipe-delimited text and the surrounding quotes are removed later in the analytics layer.
- **Code page 1252.** The files are not valid UTF-8 (mixed accent encodings). Code page 1252 reads each byte as one character, so no row can break. A few accented names display oddly; no IDs, codes, years or hours are affected.
- **All raw columns are text.** The raw tables are exact copies of the files. Type conversion happens in the analytics layer.
- **MAXERRORS + ERRORFILE.** Any rejected row is written to `C:\MSHA\errors` with a timestamp instead of being lost silently, and each script ends with a count check.
