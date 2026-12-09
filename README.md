# MSHA Safety MCP Server (Coeur Mining case study)

Claude answers questions about U.S. mine safety by querying a local SQL Server database through a read-only MCP server. Every answer can be traced to a tool call and checked against an independent reproduction from the raw files.

- **Database:** SQL Server 2025 Developer edition, database `MSHA_Safety`, built from three public MSHA files
- **MCP server:** Microsoft SQL MCP Server (Data API builder 2.1.7), started by Claude Desktop over stdio. Nothing listens on a network port
- **Read-only, two layers:** the create, update and delete tools are switched off, and every exposed view has read permission only
- **Data snapshot:** MSHA Open Government Data, downloaded 2026-12-07, about 9:45 pm CST

## What is in this repo

| Folder | Contents |
|---|---|
| `sql/` | Scripts 01 to 08: create the database, load the raw files, build clean tables, analysis views and Question 2 segment views |
| `mcp/` | The server configuration (`dab-config.json`) and the scripts that create it and register it with Claude Desktop |
| `verification/` | Independent Python reproductions, the sensitivity analysis script, and records of real Claude exchanges (screenshots plus a claim-by-claim check) |
| `docs/` | Findings, sensitivity analysis, rebuild notes and the full build log (including what failed and how it was fixed) |

The MSHA data files are not included (about 500 MB). Download them as described in step 1.

## Rebuild the database

### Prerequisites
- Windows 10 or 11
- SQL Server 2025 Developer edition, Basic install (default instance `MSSQLSERVER`, Windows Authentication)
- SQL Server Management Studio (SSMS)

### 1. Get the data
From the MSHA Open Government Data portal (https://arlweb.msha.gov/OpenGovernmentData/OGIMSHA.asp), download and unzip:
- 13 Mines Data Set (`Mines.txt`)
- 1 Accident Injuries Data Set (`Accidents.txt`)
- 10 Employment/Production Data Set, Quarterly (`MinesProdQuarterly.txt`)

Put the three `.txt` files in `C:\MSHA\raw` and create an empty error folder:
```powershell
New-Item -ItemType Directory -Path "C:\MSHA\raw","C:\MSHA\errors" -Force
```

### 2. Run the SQL scripts
In SSMS, connect to `localhost` with Windows Authentication (tick Trust Server Certificate). Open and run each script (F5) in order. Every script is safe to re-run and ends with its own check.

| Script | What it does | Expected check (2026-12-07 snapshot) |
|---|---|---|
| `01_create_database.sql` | Creates `MSHA_Safety` with schemas `raw` and `analytics` | 1 row: MSHA_Safety, SIMPLE, analytics, raw |
| `02_load_raw_mines.sql` | Loads `raw.Mines` | 92,144 rows, 0 missing |
| `03_load_raw_accidents.sql` | Loads `raw.Accidents` | 276,163 rows, 0 missing |
| `04_load_raw_quarterly.sql` | Loads `raw.MinesProdQuarterly` | 2,784,650 rows; 13,024,995,944 hours |
| `05_build_analytics_tables.sql` | Clean, typed analytics tables | All conversion checks 0; row counts equal raw |
| `06_build_analysis_views.sql` | Question 1 views, including `vw_InjuryRatesByYear` | 11 rows, 2015 to 2025 |
| `07_build_scenario_procedure.sql` | Optional: stored procedure to test alternative rules (not exposed to Claude) | Default run equals `vw_InjuryRatesByYear` |
| `08_build_q2_segment_views.sql` | Question 2 segment views | Check 1 returns no rows; check 2 totals 33,471 and 12,736 |

A newer download will give slightly different counts. Why the load settings look the way they do (no CSV mode, code page 1252) is explained in `docs/Rebuild_Database.md`.

## Set up the MCP server

### Prerequisites
- .NET SDK 9 or later: `winget install Microsoft.DotNet.SDK.10`
- Data API builder: `dotnet tool install --global Microsoft.DataApiBuilder` (built with version 2.1.7)
- Claude Desktop for Windows, signed in

### Steps (PowerShell)
```powershell
cd <repo folder>\mcp
.\01_create_dab_config.ps1          # creates dab-config.json (Question 1 view), validates it
.\03_add_q2_entities.ps1            # adds the two Question 2 views, validates
.\02_register_with_claude_desktop.ps1   # adds "msha-safety" to Claude Desktop's config (backs it up first)
```
`dab-config.json` is already in the repo, so you can skip the first two scripts and only run `02`. Then fully quit Claude Desktop (system tray icon > Quit) and reopen it.

**Connection:** the config file stores no connection string. It reads the environment variable `MSSQL_CONNECTION_STRING`, which the registration script sets to `Server=localhost;Database=MSHA_Safety;Trusted_Connection=True;TrustServerCertificate=True` (Windows sign-in, no password).

### What Claude can see
| MCP entity | Source view | Use |
|---|---|---|
| `InjuryRatesByYear` | `analytics.vw_InjuryRatesByYear` | Question 1: one row per year |
| `SegmentInjuryRates` | `analytics.vw_SegmentInjuryRates` | Question 2 Part A: rates by commodity group and operating area |
| `InjuryDrivers` | `analytics.vw_InjuryDriversBySegment` | Question 2 Part B: injuries by accident type and body part |

Tools available: `describe_entities`, `read_records`, `aggregate_records` (and `execute_entity`, which has no procedures to run). Segment level only: no mine IDs, names or report numbers are exposed.

## Run the demo
1. Open Claude Desktop, start a new chat, and turn off every connector except `msha-safety`.
2. Ask:
   > Using only the msha-safety tools: For each calendar year from 2015 through 2025, show the all-injury count, days-away injury count and operator employee hours for active U.S. metal/nonmetal mines, plus both rates per 200,000 hours. What should an operations leader take away from the trend?
3. Expand the tool calls: Claude calls `describe_entities`, then `read_records` on `InjuryRatesByYear`.
4. Check the answer against the table under Verification results. Every number should match exactly.

The Question 2 prompt is in `verification/claude_exchange_03_q2/README.md`.

## Rules used
- Population: metal/nonmetal mines (`COAL_METAL_IND = M`), all MSHA jurisdiction
- Active in a year: operator employee hours above 0 that year (the current mine status field describes today only)
- Hours: operator employee hours from the quarterly file (the denominator for both rates)
- All injuries: operator employee reports with degree of injury codes 01 to 06; contractor injuries excluded because the hours are operator-only
- Days away: degree codes 03 or 04
- One accident report = one injured person (counting reports, not summing `NO_INJURIES`)
- Rate = count x 200,000 / operator hours

## Verification results

### Question 1 (independent reproduction: `verification/independent_q1_check.py`, exact match for all 11 years)

| Year | Active mines | Operator hours | All injuries | Days-away injuries | All-injury rate | Days-away rate |
|---|---|---|---|---|---|---|
| 2015 | 11,869 | 327,637,658 | 3,528 | 1,298 | 2.15 | 0.79 |
| 2016 | 11,825 | 320,575,699 | 3,298 | 1,234 | 2.06 | 0.77 |
| 2017 | 11,902 | 326,072,345 | 3,088 | 1,190 | 1.89 | 0.73 |
| 2018 | 11,891 | 338,114,495 | 3,176 | 1,179 | 1.88 | 0.70 |
| 2019 | 11,862 | 341,579,214 | 3,169 | 1,195 | 1.86 | 0.70 |
| 2020 | 11,741 | 321,359,884 | 2,726 | 1,013 | 1.70 | 0.63 |
| 2021 | 11,639 | 325,498,687 | 2,915 | 1,150 | 1.79 | 0.71 |
| 2022 | 11,616 | 337,747,492 | 2,869 | 1,088 | 1.70 | 0.64 |
| 2023 | 11,658 | 347,575,314 | 2,936 | 1,137 | 1.69 | 0.65 |
| 2024 | 11,774 | 352,425,206 | 2,992 | 1,174 | 1.70 | 0.67 |
| 2025 | 11,749 | 351,367,814 | 2,774 | 1,078 | 1.58 | 0.61 |

Three-way match: the SQL view, the rows Claude received through MCP, and the Python script that reads the raw files directly (no SQL Server).

### Question 2
- The segment view adds back exactly to the Question 1 view for hours, injuries and days-away injuries in every year (built-in check in `sql/08`)
- Every rate, count and share in Claude's answer matches `verification/independent_q2_check.py`

### Sensitivity
`verification/sensitivity_q1_scenarios.py` reruns Question 1 under each alternative rule. The trend holds in every case (all-injury rate down 26 to 27%, days-away rate down about 23%). Including contractor injuries would overstate rates by about 16%. Details: `docs/Sensitivity_Analysis.md`.

### Edge cases found
- MSHA does not escape double quotes inside text fields (522 Mines rows, 14,535 Accidents rows), so the files are loaded as plain pipe-delimited text
- The files mix text encodings, so they are read as code page 1252
- `NO_INJURIES` repeats the event total on each person's report; summing it double counts multi-person events (354 extra cases)
- Combining gold and silver hides a split: underground silver runs above other metal mines, while gold runs well below (`verification/claude_exchange_03_q2/README.md`)

To run the Python checks, open a terminal in the folder that holds the three unzipped MSHA folders and run, for example, `python <repo folder>\verification\independent_q1_check.py`.

## A real Claude exchange
`verification/claude_exchange_02_q1/` holds the full Question 1 exchange as screenshots: the prompt, the `describe_entities` call, the `read_records` call with its returned rows, and Claude's answer, plus a README that checks every claim. Short excerpt:

**Tool call:** `read_records` with `{"entity": "InjuryRatesByYear", "orderby": ["CAL_YR asc"]}`

**Result (2 of 11 rows):**
```json
{ "CAL_YR": 2015, "ACTIVE_MINES": 11869, "OPERATOR_HOURS": 327637658, "ALL_INJURIES": 3528,
  "DAYS_AWAY_INJURIES": 1298, "ALL_INJURY_RATE": 2.15, "DAYS_AWAY_RATE": 0.79 }
{ "CAL_YR": 2025, "ACTIVE_MINES": 11749, "OPERATOR_HOURS": 351367814, "ALL_INJURIES": 2774,
  "DAYS_AWAY_INJURIES": 1078, "ALL_INJURY_RATE": 1.58, "DAYS_AWAY_RATE": 0.61 }
```

**Claude's answer (excerpt):** "The all-injury rate dropped 26% (from 2.15 to 1.58), and 2025 is the lowest year in the series." Both figures come straight from the returned rows.

The Question 2 exchange (`verification/claude_exchange_03_q2/`) shows `aggregate_records` calls that sum counts and hours before computing rates.

## Security
- No credentials anywhere: Windows Authentication only, and the connection string is passed as an environment variable
- No personal paths: scripts work out locations from their own folder and the current Windows user
- Read-only at the server and at every entity; REST and GraphQL endpoints are off
