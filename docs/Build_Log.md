# Coeur Mining Case Study: Build Log

Every step is recorded here, including what failed and how it was fixed.

## Requirements summary (from the exercise doc and Steve's email)

- Build a LOCAL database from 3 MSHA files: Mines (13), Accidents (1), Quarterly Employment/Production (10)
- Build an MCP server and connect Claude to it with READ-ONLY access
- Q1: For 2015 to 2025, active U.S. metal/nonmetal mines: all-injury count, days-away count, operator hours, and both rates per 200,000 hours
- Q2: One follow-up question relevant to a precious-metals leader (industry or segment level only)
- Independently reproduce an injury count, an hours total and a rate
- Document one data limitation or edge case
- Share a GitHub repo (server, rebuild steps, verification results, one real Claude exchange). No credentials or personal paths
- Slides: About you, Experience, Case study + live demo (most time), Where you could help Coeur
- Presentation: Wednesday Dec 9, 2026, 12 noon CST, Wacker Drive office

## Tool choices (Microsoft stack, matching Coeur)

- Database: SQL Server (local install on laptop)
- Management tool: SQL Server Management Studio (SSMS)

## Step 0: Data snapshot (2026-12-07)

Raw files already downloaded and extracted into `Datasets/`.

| File | Size | Lines (incl. header) |
|---|---|---|
| Mines.txt | 39.5 MB | 92,145 |
| Accidents.txt | 229.6 MB | 276,164 |
| MinesProdQuarterly.txt | 264.0 MB | 2,784,651 |

Format notes (matter for loading):
- Pipe `|` delimited, text values wrapped in double quotes, Windows line endings (CRLF)
- Header row on line 1
- Accidents has a free-text NARRATIVE column (may contain pipes or quotes)

Key join and filter fields:
- MINE_ID links all three files
- COAL_METAL_IND = 'M' identifies metal/nonmetal
- Mines.CURRENT_MINE_STATUS is TODAY's status only, so historical activity must come from another source (likely hours reported in the quarterly file)
- Accidents.DEGREE_INJURY_CD defines injury types; codes 03 and 04 involve days away from work
- Quarterly.HOURS_WORKED is the denominator for both rates

Download date: 2026-12-07, around 9:45 pm CST (confirmed by Akshat; matches the file timestamps).

## Step 1: Check for existing SQL Server install
Status: done (2026-12-07)

What we ran (Windows PowerShell 5.1, not as administrator):
```powershell
Get-Service | Where-Object { $_.Name -like 'MSSQL*' -or $_.Name -like 'SQLAgent*' -or $_.Name -like 'SQLBrowser*' } | Format-Table Name, DisplayName, Status
Get-ChildItem "C:\Program Files*\Microsoft SQL Server Management Studio*" -ErrorAction SilentlyContinue | Select-Object FullName
```
Result: both commands returned nothing. No SQL Server services and no SSMS on the laptop.
Decision: clean install, so no risk of conflicting versions.

## Step 2: Install SQL Server 2025 Developer edition
Status: in progress

Why this edition:
- Developer edition is free for non-production development and testing, with the full feature set
- Express is also free but has database size, memory and CPU limits; Developer has none of those
- Installing via the Basic option gives the Enterprise Developer edition, a default instance named MSSQLSERVER, and Windows authentication (no passwords to store, which also keeps credentials out of the GitHub repo)

Download page: https://www.microsoft.com/en-us/sql-server/sql-server-downloads (SQL Server 2025 Developer)

Status: done (2026-12-07). Installation completed successfully on the first attempt.

Install summary (from the final installer screen):
| Item | Value |
|---|---|
| Edition | SQL Server 2025 Enterprise Developer Edition |
| Version | 17.0.1000.7, RTM |
| Instance name | MSSQLSERVER (the default instance, so we connect with just `localhost`) |
| Features installed | SQLENGINE (database engine only) |
| SQL administrator | the Windows account that ran the installer (redact machine and user name before publishing) |
| Connection string | `Server=localhost;Database=master;Trusted_Connection=True;` |

Notes:
- `Trusted_Connection=True` means Windows authentication: no username or password in the connection string
- `master` is SQL Server's built-in system database. We will create our own database for the MSHA data instead of putting tables in master
- Install logs are under the SQL Server program folder (`...\Microsoft SQL Server\170\Setup Bootstrap\Log`) if we ever need to troubleshoot

## Step 3: Install SQL Server Management Studio (SSMS)
Status: in progress

Installer: Visual Studio Installer, SSMS 22 (version 22.12.1)
Workload screen: SSMS Core Components are always installed. Five optional workloads are offered: AI Assistance, Business Intelligence, Hybrid and Migration (pre-checked by default), Code tools, Database DevOps.
Decision: install core only. Unchecked Hybrid and Migration (it is for moving SQL Server to Azure, not needed for a local database). Left AI Assistance off so the only AI in the demo is Claude through the MCP server, which keeps the story clean.

Result: SSMS 22 (22.12.1) installed successfully on the first attempt (2026-12-07). Visual Studio Installer reports all installations up to date.
Next: launch SSMS and connect to localhost.

First launch notes:
- SSMS asked to sign in to Visual Studio: skipped (sign-in only syncs settings and links Azure or GitHub; not needed for a local database, and it keeps the rebuild free of accounts)
- Connect dialog: Server Name `localhost`, Windows Authentication, Encrypt = Mandatory (default), Trust Server Certificate = ticked
- Why the tick is needed: the connection is always encrypted, and a new local SQL Server uses a self-signed certificate that SSMS will not trust by default

Status: done (2026-12-07). Connected on the first attempt. Object Explorer shows localhost (SQL Server 17.0.1000.7).
Observation: SQL Server Agent shows "Agent XPs disabled". Agent is the job scheduler; we do not need scheduled jobs for this exercise, so it stays off.

## Step 4: Create the database and schemas
Status: done (2026-12-07). Ran `sql/01_create_database.sql` in SSMS on the first attempt. Result row: MSHA_Safety | SIMPLE | analytics, raw. Database now visible in Object Explorer.

Script: `sql/01_create_database.sql` (saved in the project folder so the rebuild is repeatable)
- Database name: `MSHA_Safety`
- Recovery model: SIMPLE (keeps the transaction log small during large loads; acceptable because the database can always be rebuilt from the raw files)
- Schemas: `raw` (files loaded exactly as downloaded) and `analytics` (cleaned tables and views that Claude will query)
- Script is safe to re-run: each step checks whether the object already exists

## Step 5: Profile the raw files before loading
Status: done (2026-12-07)

Method: parsed each file with a standard CSV reader (pipe delimiter, double-quote text qualifier), counted rows, checked every row has the header's column count, measured the longest value in every column, and counted empty values. Purpose: size the SQL tables correctly and find anything that would break a load.

| File | Columns | Data rows | Rows with wrong column count | Years covered |
|---|---|---|---|---|
| Mines.txt | 59 | 92,144 | 1 | n/a (one row per mine, current snapshot) |
| Accidents.txt | 57 | 276,163 | 0 | 2000 to 2026 |
| MinesProdQuarterly.txt | 13 | 2,784,650 | 0 | 2000 to 2026 |

Format: plain ASCII, CRLF line endings, header on line 1, no line breaks or pipes inside any text value.
Quarterly file split: 2,438,649 metal/nonmetal rows (M) and 346,001 coal rows (C).

### Edge case found: one malformed row in Mines.txt
- Line 4,475, mine 0203413 ("Plant 1", Arizona, construction sand and gravel)
- The DIRECTIONS_TO_MINE text ends with a stray double quote: `...East to plant""|"Good Year"`
- A standard CSV parser reads `""` as an escaped quote, so it merges DIRECTIONS_TO_MINE and NEAREST_TOWN and the row comes out with 58 columns instead of 59
- Impact on the analysis: none of the fields we need (MINE_ID, COAL_METAL_IND, commodity) are affected, but a strict loader will reject the row. We must handle it on load and not silently drop a mine
- To decide at load time: how to keep this row

### Key field findings (from the Definition Files and value counts)
- DEGREE_INJURY_CD values in Accidents: 00 Accident only (30,671), 01 Fatality (1,223), 02 Permanent disability (2,490), 03 Days away only (89,354), 04 Days away and restricted (20,919), 05 Restricted only (43,770), 06 No days away, no restriction (71,945), 07 Occupational illness (10,650), 08 Natural causes (1,558), 09 Non-employees (577), 10 All other incl. first aid (2,096), ? No value (910)
- Code 00 means no injury; codes 08, 09 and 10 and "?" need a decision on whether they count as qualifying injuries
- CONTRACTOR_ID is empty on 247,322 of 276,163 accident rows; a filled CONTRACTOR_ID marks a contractor injury, which must be excluded because the hours file is operator-only
- NO_INJURIES: "Zero is a valid number if no employees were injured or if the injury was not reportable"
- HOURS_WORKED: operator employee hours per mine, quarter and subunit; can be zero; 4 rows empty
- CURRENT_MINE_STATUS describes today only (Abandoned, Active, Intermittent, New Mine, NonProducing, Temporarily Idled), so it cannot tell us whether a mine was active in 2015. Plan: treat a mine as active in a year if it reported operator hours > 0 in that year
- Both Accidents and Quarterly share SUBUNIT_CD, CAL_YR and CAL_QTR, which lets us align injuries and hours at the same level

Download date: 2026-12-07, around 9:45 pm CST (confirmed).

## Step 6: Copy raw files to a neutral load folder
Status: done (2026-12-07). First attempt.

```powershell
New-Item -ItemType Directory -Path "C:\MSHA\raw" -Force
Copy-Item -Path "<project folder>\Datasets\*\*.txt" -Destination "C:\MSHA\raw"
Get-ChildItem "C:\MSHA\raw" | Format-Table Name, Length
```
Result: 6 files copied. Byte sizes match the originals exactly (Accidents.txt 229,616,882; Mines.txt 39,453,380; MinesProdQuarterly.txt 263,976,087; plus the three Definition Files).

Why a separate folder:
- A short fixed path with no OneDrive sync makes the rebuild steps identical on any machine
- OneDrive can keep files online-only, which a database load cannot read
- Correction to my first explanation: because we connect with Windows Authentication, BULK INSERT reads local files as the logged-in Windows user, not as the SQL Server service account. So permissions were not the main reason; portability and OneDrive are.

## Step 7: Load Mines.txt into raw.Mines
Status: in progress

Script: `sql/02_load_raw_mines.sql`
Design choices:
- Raw layer keeps every column as text (VARCHAR). Typing happens later in the analytics layer, so the load never fails on a bad date or number and the raw table matches the file exactly
- BULK INSERT with FORMAT = 'CSV' (handles the double-quoted text)
- MAXERRORS = 10 plus an ERRORFILE in C:\MSHA\errors: any rejected row is written to a file instead of being lost silently. This is how we expect to catch the malformed mine 0203413 row
- Check query compares rows loaded to the 92,144 expected from the profile and checks whether mine 0203413 made it in

### Attempt 1 (v1 script): FAILED
- Error: `Msg 4879: Bulk load failed due to invalid column value in CSV data file C:\MSHA\raw\Mines.txt in row 2265, column 58.` followed by Msg 7399 and 7330 (generic follow-on errors from the BULK provider)
- MAXERRORS and ERRORFILE did not help: a CSV parsing error is fatal and stops the whole load, it is not counted as a skippable row error. raw.Mines was left empty
- Root cause: line 2265 (a mine in Alabama) has double quotes INSIDE a quoted text value: `...At the 1st "Y" go to the right...`. The CSV standard requires inner quotes to be doubled (`""Y""`); MSHA's export does not do that
- Re-profiling with a stricter check (2026-12-07):
  - Mines.txt: 522 rows have unescaped or unbalanced quotes inside text (first at line 2265)
  - Accidents.txt: 14,535 rows have them (first at line 58, mostly in NARRATIVE)
  - Correction to Step 5: my first profile used a lenient CSV reader that quietly "fixed" these rows, so it reported only 1 bad row. The stricter check is the reliable one. Lesson: profile with the same rules the loader uses
- Key safety check: splitting each line on the pipe gives exactly 59 fields for all 92,145 Mines lines, 57 for all 276,164 Accidents lines and 13 for all 2,784,651 Quarterly lines. So no value contains a pipe, and the pipe alone is a reliable column separator

### Fix (v2 script)
- Removed FORMAT = 'CSV' and FIELDQUOTE. Load as plain pipe-delimited text
- Text values arrive WITH their surrounding double quotes (e.g. `"0100003"`). That is acceptable and even preferable for a raw layer: it is byte-for-byte what MSHA published
- Quote removal moves to the analytics layer, where it is one explicit, documented rule
- Mine 0203413 (the stray `""` row from Step 5) should now load normally

### Attempt 2 (v2 script): PARTIAL, 2 rows rejected
- Result: rows_loaded 92,142 of 92,144 expected (2 missing); distinct mine IDs 92,142; mine 0203413 (the stray `""` row) loaded fine; first mine 0100003 present
- Messages: `Msg 4863: Bulk load data conversion error (truncation) for row 91868, column 59 (NEAREST_TOWN)`. Error file written to `C:\MSHA\errors\mines_errors_20261207_230217.txt`
- MAXERRORS + ERRORFILE worked as designed this time: the bad rows were skipped and captured instead of stopping the load, and the check query caught the gap
- Root cause: character encoding. The script told SQL Server the file is UTF-8 (CODEPAGE 65001). Byte check of all three files (2026-12-07):
  - Mines.txt: not valid UTF-8; 232 lines contain non-ASCII bytes (mix of UTF-8 accent pairs and stray single bytes)
  - Accidents.txt: not valid UTF-8; 92 lines with non-ASCII bytes
  - MinesProdQuarterly.txt: not valid UTF-8; 418 lines, all single-byte Latin-1 accents (e.g. 0xF1 = n with tilde, as in Puerto Rico place names)
  - Note: the Linux `file` command had reported "ASCII text" in Step 0 because it only samples the start of a file. Another lesson: check the whole file
- When SQL Server meets an invalid UTF-8 byte it can misread where a value ends, which produced the truncation

### Fix (v3 script)
- CODEPAGE changed from 65001 (UTF-8) to 1252 (Windows Western). Code page 1252 maps every byte to exactly one character, so no byte can break a row
- Trade-off: a handful of accented names will display as two odd characters (for example `Ã±` instead of `ñ`). This affects only names and free text, never the IDs, codes, years or hours used in the analysis

### Attempt 3 (v3 script): SUCCESS
- Result: rows_loaded 92,144 = rows_expected 92,144; rows_missing 0; distinct mine IDs 92,144 (one row per mine, as the Definition File says); mine 0203413 present; first mine 0100003 present
- Messages: `(92144 rows affected)`, no errors. "Query executed successfully"
- Step 7 status: done (2026-12-07), after 3 attempts

## Step 8: Load Accidents.txt and MinesProdQuarterly.txt
Status: done (2026-12-07). Both loaded on the first attempt

Scripts: `sql/03_load_raw_accidents.sql` and `sql/04_load_raw_quarterly.sql`, using the exact settings proven on Mines (pipe delimiter, no CSV mode, CODEPAGE 1252, MAXERRORS + timestamped ERRORFILE).

Independent check totals, computed outside SQL Server by reading the raw files with a separate script (2026-12-07):
| File | Rows | Other checks |
|---|---|---|
| Accidents.txt | 276,163 | 276,163 distinct DOCUMENT_NO (one row per report, as documented); 147,376 metal/nonmetal rows |
| MinesProdQuarterly.txt | 2,784,650 | total HOURS_WORKED = 13,024,995,944 across all rows; 2,438,649 metal/nonmetal rows |

Each script's check query compares what SQL Server loaded against these numbers. This is the first layer of the "independently reproduce" requirement: the raw totals match a second tool.

### Results (2026-12-07)
| Check | Loaded in SQL Server | Expected (independent script) | Match |
|---|---|---|---|
| Accidents rows | 276,163 | 276,163 | yes |
| Accidents distinct DOCUMENT_NO | 276,163 | 276,163 | yes |
| Accidents metal/nonmetal rows | 147,376 | 147,376 | yes |
| Quarterly rows | 2,784,650 | 2,784,650 | yes |
| Quarterly total HOURS_WORKED | 13,024,995,944 | 13,024,995,944 | yes |
| Quarterly metal/nonmetal rows | 2,438,649 | 2,438,649 | yes |

- Load times: Accidents about 1 second, Quarterly about 3 seconds
- No rows rejected in either file (error files not used)
- Quarterly showed `Warning: Null value is eliminated by an aggregate or other SET operation.` This is expected and harmless: 4 rows have an empty HOURS_WORKED (found in the Step 5 profile), and SUM() skips them. The independent script also skipped them, which is why the totals match

## Database setup phase: complete
All three MSHA files are in SQL Server as exact raw copies, and every load is verified against counts produced by a separate tool. Next phase: the analytics layer (remove quotes, convert types, define the population and the injury and hours rules).

## Planned Microsoft stack for the remaining phases (decided 2026-12-07)
- Analytics layer: T-SQL tables, views and stored procedures inside SQL Server
- MCP server: Microsoft SQL MCP Server, which is part of Data API builder (DAB), Microsoft's open-source tool that exposes chosen tables, views and stored procedures through REST, GraphQL and MCP, with role-based permissions. It runs locally with the DAB command-line tool on .NET. To be confirmed when we reach that phase
- Implication for design now: build the analysis as clearly named views and stored procedures with good descriptions, because those are what DAB will expose to Claude, and expose them read-only

## Step 9: Build clean, typed analytics tables
Status: done (2026-12-07), first attempt, 54 seconds

Script: `sql/05_build_analytics_tables.sql`
This step only CLEANS. No business rules yet (no filtering by year, mine type, injury code or contractor).

Rules applied to every column:
1. Remove the surrounding double quotes
2. Trim spaces (for example the code `"? "` becomes `?`)
3. Empty text becomes NULL
4. Dates (mm/dd/yyyy) become DATE; counts, hours and experience become numbers. TRY_CONVERT returns NULL instead of failing, and a check query counts any value that existed as text but failed to convert (should be 0)

Format check run before writing the script (2026-12-07): every MINE_ID is 7 digits, every date is mm/dd/yyyy, CAL_YR is 4 digits, HOURS_WORKED is digits only. The key MINE_ID + SUBUNIT_CD + CAL_YR + CAL_QTR has no duplicates across all 2,784,650 quarterly rows.

Tables kept (only analysis columns, original MSHA column names for traceability):
| Table | Primary key | Columns kept |
|---|---|---|
| analytics.Mines | MINE_ID | 14 (status, type, state, commodity SIC and canvass fields) |
| analytics.Accidents | DOCUMENT_NO | 33 (mine, contractor, subunit, dates, degree of injury, classification, accident type, occupation, activity, source, nature, body part, days lost and restricted, narrative) |
| analytics.QuarterlyHours | MINE_ID + SUBUNIT_CD + CAL_YR + CAL_QTR | 10 (hours, average employees, state, coal/metal indicator) |

The primary keys do two jobs: they speed up the joins, and SQL Server refuses to create one if the key has duplicates, so a successful run proves each key is unique.

### Result
- "Query executed successfully". All three primary keys created, so MINE_ID, DOCUMENT_NO and MINE_ID + SUBUNIT_CD + CAL_YR + CAL_QTR are proven unique
- Conversion checks: every visible bad_ column = 0 (Mines: CURRENT_STATUS_DT, NO_EMPLOYEES; Accidents: ACCIDENT_DT, CAL_YR, CAL_QTR, NO_INJURIES, TOT_EXPER, MINE_EXPER, JOB_EXPER, SCHEDULE_CHARGE, DAYS_RESTRICT; Quarterly: CAL_YR, CAL_QTR, AVG_EMPLOYEE_CNT, HOURS_WORKED, COAL_PRODUCTION). bad_DAYS_LOST was off-screen to the right; to confirm
- Row counts: analytics equals raw for all three tables (92,144 / 276,163 / 2,784,650)
- Note: SSMS showed "9 errors" (Invalid object name 'raw.Mines') in the Error List. These are IntelliSense warnings, not execution errors: the editor's cached list of tables was built before the raw tables existed. Fix: Edit > IntelliSense > Refresh Local Cache (Ctrl+Shift+R). The query itself ran without errors

## Step 10: Define the business rules (population, injuries, hours)
Status: decisions made 2026-12-07; views script written

Evidence gathered with an independent script over the raw files, limited to 2015 to 2025 and mines whose Mines.COAL_METAL_IND = M:
- Population flag consistency: every quarterly hours row flagged M belongs to a mine whose Mines record is M, and no accident flagged M belongs to a non-M mine. (Correction found later in Step 10: the reverse is not perfectly clean; see 'Edge case: classification changes over time' below.)
- Territories: metal/nonmetal operator accidents 2015 to 2025 in PR 204, VI 13, GU 2, MP 1
- Contractor rows (CONTRACTOR_ID filled): 5,259, to be excluded because the hours file is operator-only
- Operator accidents by DEGREE_INJURY_CD: 00 Accident only 1,947; 01 Fatality 169; 02 Permanent disability 383; 03 Days away only 7,820; 04 Days away and restricted 4,916; 05 Restricted only 10,295; 06 No days away, no restriction 9,889; 07 Occupational illness 1,574; 08 Natural causes 418; 09 Non-employees 170; 10 All other incl. first aid 301
- Activity alignment: first check said 15 operator accident rows fall in a mine-year with zero hours. That check used the quarterly file's own M flag. Re-run with the agreed rule (Mines classification), only 8 operator reports fall in non-active mine-years, and only 1 of them is a qualifying injury (code 06). See correction below
- Subunits: hours exist for all subunits that have accidents, including 99 (office workers at the mine site, 470.6 million hours). Keep all subunits on both sides
- Edge case to verify: NO_INJURIES is defined as injuries resulting from the accident, and about 300 operator reports show values of 2 to 9 (for example, 8 fatality reports show 2). If each injured person has their own report, summing NO_INJURIES would double count. Checked: of 161 metal/nonmetal events (2015 to 2025, same mine, date and time) with NO_INJURIES of 2 or more, 147 have more than one report and 139 have exactly as many reports as NO_INJURIES (for example a 3-person event has three reports each showing 3). So NO_INJURIES repeats the event total on every person's report. Decision: count reports (DOCUMENT_NO), never sum NO_INJURIES

### Decisions (made by Akshat, 2026-12-07)
| Rule | Decision | Reason |
|---|---|---|
| R1 Population | Mines.COAL_METAL_IND = 'M' | Field the exercise points to; 0 conflicts with the flags in the other two files |
| R2 Geography | All MSHA jurisdiction: 50 states, DC and territories (PR, VI, GU, MP) | Matches how MSHA reports national figures; territories add about 220 reports over 11 years |
| R3 Active mine-year | Operator hours > 0 in that year (all subunits and quarters) | Mines.CURRENT_MINE_STATUS is today's status only; reported hours show actual activity each year |
| R4 Workers | Operator employees only (CONTRACTOR_ID empty) | The hours file is operator-only; 5,259 contractor reports excluded |
| R5 All-injury | DEGREE_INJURY_CD 01 to 06 | Standard injury definition; excludes accident-only (00), occupational illness (07), natural causes (08), non-employees (09), first aid/other (10) |
| R6 Days away | DEGREE_INJURY_CD 03 or 04 | The two codes whose definition includes days away from work |
| R7 Counting | Count reports, not NO_INJURIES | NO_INJURIES repeats the event total (see check above) |
| R8 Alignment | Injury counts only if its mine-year is active | Numerator and denominator cover exactly the same mines and years; drops 1 qualifying report (33,472 to 33,471) |

### Independent reproduction (done before running the SQL)
Script: `verification/independent_q1_check.py`. Reads the three raw text files directly (no SQL Server) and applies R1 to R8 separately. Expected results the SQL view must match:

| Year | Active mines | Operator hours | All injuries | Days away | All-injury rate | Days-away rate |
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

Note for later: the exercise lets us choose the reproduction method. A Microsoft-native second check (for example Power Query in Excel or Power BI) could be added for the presentation.

### Views script
`sql/06_build_analysis_views.sql` creates:
- `analytics.vw_ActiveMetalMineYears`: one row per active metal/nonmetal mine per year (R1 to R3)
- `analytics.vw_QualifyingInjuries`: one row per qualifying operator injury with descriptive fields for follow-up questions (R1 to R8)
- `analytics.vw_InjuryRatesByYear`: the Question 1 table, 2015 to 2025

### Correction and edge case: classification changes over time (found 2026-12-07)
- Reconciling counts: 33,472 qualifying operator reports at metal/nonmetal mines 2015 to 2025; 33,471 fall in active mine-years; the 1 dropped report is at a mine with no quarterly hours row that year
- My earlier figure of "15 reports in zero-hour mine-years" came from testing against the quarterly file's own COAL_METAL_IND flag instead of the Mines classification
- Why the two differ: 8 mines that are metal/nonmetal in today's Mines file reported some hours flagged as coal (C) in the quarterly file between 2015 and 2024 (for example mines 3609086, 3607079, 4003525). Hours involved are tiny (2,655 to 123,833 per year, against 320 to 352 million total)
- Lesson: Mines.COAL_METAL_IND is a current-day classification, just like CURRENT_MINE_STATUS. Our rule applies it to both injuries and hours, so the two sides stay consistent, and the effect on rates is below 0.01

## Step 10b: Sensitivity analysis of every business rule (requested by Akshat)
Purpose: the panel said they care about "the choices you made and what you learned". For every decision, compute what the answer would have been with the other option, so the presentation can show which choices matter and which do not.
Script: `verification/sensitivity_q1_scenarios.py` (reads the raw files directly, independent of SQL Server)
Results also written to `Documentation/Sensitivity_Analysis.md`

## Step 10 result: views built and verified (2026-12-07)
- `sql/06_build_analysis_views.sql` ran successfully in about 1 second; 11 rows returned
- Every value in all 11 rows (active mines, operator hours, all injuries, days-away injuries, both rates) matches the independent Python reproduction exactly. Question 1 is reproduced by two separate methods
- Also confirmed by Akshat: bad_DAYS_LOST = 0 in the Step 9 conversion check, so all conversion checks are 0
- SSMS Error List now shows 68 "errors" (for example Invalid object name 'raw.Mines'). Same stale IntelliSense cache as Step 9, not execution errors. Fix: Ctrl+Shift+R

## Step 11: Scenario stored procedure for the live demo
Status: PARKED (2026-12-07). Akshat decided to stay focused on what the exercise asks for and move to the MCP server. The script exists but has not been run; the sensitivity results stay documented in Sensitivity_Analysis.md. Can be revisited if time allows
Script: `sql/07_build_scenario_procedure.sql` creates `analytics.usp_GetInjuryRatesByYear`
- With no parameters it returns the chosen rules (must equal the view: Test 1)
- Switches for each alternative from Step 10b: occupational illness, first aid/other, permanent disability as days away, exclude territories, include contractors (illustration only, flagged in the output)
- Every result includes a RULES_APPLIED column stating in words which rules produced it, so Claude can explain the answer and the panel can see the definition behind every number
- Test 2 runs all scenarios and must match Sensitivity_Analysis.md (independent Python)
- Why a stored procedure: Microsoft's SQL MCP Server (Data API builder) can expose stored procedures as tools with typed parameters, so a plain-language "what if" becomes a tool call with explicit parameter values

# Phase 2: Local MCP server

## Step 12: Choose the MCP server
Status: decided 2026-12-07
- Choice: Microsoft SQL MCP Server, part of Data API builder (DAB), Microsoft's free, open-source tool. Matches Coeur's Microsoft stack
- How it works: a JSON config file (dab-config.json) lists exactly which tables and views Claude may use, with permissions per entity. Anything not listed is invisible to Claude
- Read-only: each entity gets "read" permission only, so the server offers no create, update or delete
- Transport: stdio. Claude Desktop starts the server itself with `dab start --mcp-stdio`, so nothing listens on a network port and everything stays on the laptop
- Prerequisites per Microsoft's quickstart: .NET 9 or later, SQL Server 2016 or later, Data API builder 1.7 or later (2.0 recommended)
- Reference: https://learn.microsoft.com/en-us/azure/data-api-builder/mcp/quickstart-visual-studio-code

## Step 13: Check prerequisites (.NET and Claude Desktop)
Status: in progress
- `dotnet --list-sdks` returned nothing (no error). Meaning: the `dotnet` command exists, so a .NET runtime is installed (other Windows apps often install one), but no .NET SDK. Data API builder installs as a .NET tool, which needs the SDK
- Next: install the .NET 10 SDK (current long-term support release, meets the ".NET 9 or later" requirement)
- Installed with `winget install Microsoft.DotNet.SDK.10`: Microsoft .NET SDK 10.0.404, installer hash verified, "Successfully installed" (first attempt, 2026-12-07)
- Claude client: Claude Desktop for Windows, already installed and signed in. This is the client that will start the MCP server and that the panel will see in the demo
Status: done

## Step 15: Install Data API builder (DAB) CLI
Status: in progress
- Installed as a global .NET tool so the `dab` command works from any folder, including when Claude Desktop starts it
- Requirement: version 1.7 or later (MCP support); 2.0 recommended
- Installed with `dotnet tool install --global Microsoft.DataApiBuilder`: version 2.1.7 (meets the 1.7+ requirement for MCP). First attempt, 2026-12-07
- .NET first-run notes (telemetry notice, HTTPS dev certificate created) are normal and need no action
Status: done

## Step 16: Create the MCP server configuration (dab-config.json)
Status: done (2026-12-07), first attempt
Script: `mcp/01_create_dab_config.ps1` (uses the official `dab init`, `dab configure`, `dab add`, `dab validate` commands so the build is repeatable)
Design:
- Connection string kept out of the file: the config refers to the environment variable MSSQL_CONNECTION_STRING. No machine names or credentials go into GitHub
- Connection string: `Server=localhost;Database=MSHA_Safety;Trusted_Connection=True;TrustServerCertificate=True;Application Name=MSHA-MCP` (Windows authentication, no password; Application Name lets SQL Server show which connections came from the MCP server)
- Only MCP is enabled; REST and GraphQL are off
- Read-only, two layers: (1) the create_record, update_record and delete_record MCP tools are switched off server-wide; (2) every entity gets "anonymous:read" permission only
- Remaining MCP tools: describe_entities, read_records, aggregate_records (count/sum/avg/min/max with group by, useful for segment-level Question 2), execute_entity (only works on stored procedures, none exposed)
- First entity: InjuryRatesByYear = analytics.vw_InjuryRatesByYear, key field CAL_YR, with a description that tells Claude exactly what each column means. Further entities added after the first end-to-end test
- Reference: https://learn.microsoft.com/en-us/azure/data-api-builder/mcp/data-manipulation-language-tools

### Result
- Every command succeeded; `dab validate` reported "Config is valid" (it connected to MSHA_Safety and found the view)
- Generated file reviewed: connection string is `@env('MSSQL_CONNECTION_STRING')`; REST and GraphQL disabled; MCP enabled; create-record, update-record and delete-record = false; describe-entities, read-records, aggregate-records, execute-entity = true; InjuryRatesByYear has key field CAL_YR and anonymous:read only
- Warning: "One or more entities are missing `fields` definition while MCP is enabled. It's recommended to define fields explicitly." Not an error. To address later by adding field-level descriptions, which also helps Claude choose the right columns
- Note: the entity-level "rest" and "graphql" settings say enabled, but the runtime-level switches are off, so neither endpoint runs

## Step 17: Register the MCP server with Claude Desktop
Status: in progress
Script: `mcp/02_register_with_claude_desktop.ps1`
- Finds Claude Desktop's config file (standard install and Microsoft Store install locations), backs it up, and adds one server entry named "msha-safety" without touching other settings
- Entry: command = the full path of dab.exe (Claude Desktop may not see the PATH change made when the .NET tool was installed, so the full path is safer); args = `start --mcp-stdio role:anonymous --loglevel error --config <mcp folder>\dab-config.json`; env = MSSQL_CONNECTION_STRING
- Written as UTF-8 without a byte-order mark because a BOM can stop JSON from parsing
- No personal paths are typed in the script; they are worked out from the script's folder and the current Windows user
- After running: fully quit and reopen Claude Desktop so it starts the server

### Attempt 1: FAILED (safety check stopped the script before any change)
- Error: `dab.exe not found at C:\Users\<user>\.dotnet\tools\dab.exe`
- Cause: I assumed the default .NET global tools folder. The `dab` command works in PowerShell, so it is installed, just in a different folder on this machine
- Claude Desktop's config was not touched (the check runs before the backup and edit)
- Fix (v2): the script now asks Windows where the `dab` command lives (`Get-Command dab`) and prints that path, instead of assuming it

### Attempt 2: SUCCESS (script)
- dab command found at `C:\Users\<user>\.dotnet\tools\dab.cmd`. The .NET tool on this machine is a .cmd launcher, not a .exe, which is why v1's check for dab.exe failed
- Claude Desktop is the Microsoft Store edition: its config lives at `%LOCALAPPDATA%\Packages\Claude_<id>\LocalCache\Roaming\Claude\claude_desktop_config.json`. The script's Store-location check found it
- No config file existed yet, so one was created with a single server: msha-safety
- Watch item: some apps cannot start a .cmd file directly. If Claude Desktop reports the server failed to start, the fix is to launch it through cmd.exe or dotnet instead
- Next: fully quit and reopen Claude Desktop, then check Settings > Developer

### First connection test: server not visible in Claude Desktop
- After restarting Claude Desktop, msha-safety does not appear in a new chat's tools list. Settings has no "Developer" page in this version
- Log check: no `logs` folder was found in either Claude Desktop location (Store: LocalCache\Roaming\Claude\logs; standard: %APPDATA%\Claude\logs). So Claude Desktop has not written any MCP log, which suggests it never tried to start the server, rather than trying and failing
- Next: inventory where this Claude Desktop install actually keeps its settings
- Inventory result: Claude Desktop version 18.35363.2.0 (Store package Claude_<id>). A search for every claude_desktop_config.json on the account found TWO:
  1. `%LOCALAPPDATA%\Claude-Data\claude_<id>\claude_desktop_config.json` (already existed: this is the file this Claude Desktop build actually reads)
  2. `%LOCALAPPDATA%\Packages\Claude_<id>\LocalCache\Roaming\Claude\claude_desktop_config.json` (the one our script created; ignored by the app)
- Root cause: newer Claude Desktop builds keep their live config in a `Claude-Data` folder, not the location in most published guides
- Fix (script v3): also look in `%LOCALAPPDATA%\Claude-Data\claude_*` and update any config file found there, with a backup first and all existing settings kept

### Attempt 3 (script v3): SUCCESS (2026-12-08, 00:18)
- Updated both config files, each backed up first (backup suffix 20261208_001807)
- Live file `%LOCALAPPDATA%\Claude-Data\claude_<id>\claude_desktop_config.json`: existing settings kept, msha-safety added (it was the only MCP server)
- Next: fully quit and reopen Claude Desktop, check a new chat's tools list

### Connection test 2: Claude Desktop now starts the server, but it exits immediately
- Claude Desktop notice: "msha-safety couldn't start."
- Log (mcp-server-msha-safety): "Using MCP server command: ...\.dotnet\tools\dab.cmd" then "Server started and connected successfully" at 06:19:30.693Z, then "Server transport closed unexpectedly, this is likely due to the process exiting early" about 0.3 seconds later
- Progress: Claude Desktop reads the right config and can launch dab.cmd (so the .cmd launcher is not the problem). The dab process itself stops right after starting
- The log has no reason because the entry starts dab with `--loglevel error` and Claude Desktop only shows what the server writes to its error output
- Next: run the identical command by hand in PowerShell to see dab's own error message
- Manual run (same command, same connection string, WITHOUT `--loglevel error`): dab started and stayed running, waiting for an MCP client, until stopped with Ctrl+C. So the config, database connection and dab itself are fine
- Remaining differences from Claude Desktop's launch: (1) the `--loglevel error` argument, (2) how the environment variable is passed. Testing (1) next
- Manual run WITH `--loglevel error`: dab printed `ERROR(S): Option 'loglevel' is unknown.` and exited immediately. ROOT CAUSE FOUND
- Why: Microsoft's MCP quickstart shows `--loglevel`, but Data API builder 2.1.7 spells it `--log-level` (its own help lists `--log-level`, `--verbose`, `--mcp-stdio`, `-c/--config`, and the positional `role`). The documentation and the installed version disagree
- Lesson: when a documented command fails, check the tool's own `--help` for the installed version
- Fix (script v4): the Claude Desktop entry now passes `--log-level Error`. Re-run the registration script, then restart Claude Desktop

### Attempt 4 (script v4): SUCCESS (2026-12-08, 00:24)
- After re-registering with `--log-level Error` and restarting Claude Desktop, msha-safety appears in a new chat's tools list, switched on, with no error
- Step 17 status: done. Claude Desktop starts Microsoft's SQL MCP Server locally over stdio

## Step 18: First end-to-end test (plain-language question to tool call to answer)
Status: in progress
- Test question asks for the 2015 and 2025 rates; expected from the verified view: 2015 all-injury 2.15, days-away 0.79; 2025 all-injury 1.58, days-away 0.61
- Capture: the tool call (tool name and parameters), the raw result it returned, and Claude's answer. This is the "real Claude exchange" the exercise asks for
- First end-to-end check done by Claude itself through the MCP connection (2026-12-08, about 00:25): `describe_entities` returned exactly one entity, InjuryRatesByYear, with permission READ only; `read_records` returned all 11 rows, identical to the SQL view and the independent Python reproduction. Record saved: `verification/claude_exchange_01_first_connection.md`
- Observed: `describe_entities` shows `"fields": []` for the view, which matches the earlier dab validate warning. Adding field definitions with descriptions will let Claude see column names and meanings before it queries

# Phase 3: Answer the questions, build the story, organize the material (started 2026-12-08)
- Created `Documentation/Requirements_Checklist.md`: every requirement from the exercise and the email, with status and where the evidence lives
- Q2 exploration (independent script over raw files, chosen rules, 2015-2025): rates by commodity group. Gold mines have the lowest rates of any group (all-injury 1.25 in 2015-2019, 1.19 in 2020-2025); silver mines started highest (3.20) and improved most (2.11) but have few hours (31 million); by subunit, gold/silver operations run below other metal/nonmetal mines underground (1.75 vs 2.49), at surface areas of underground mines (2.03 vs 4.08), in open pits (1.38 vs 1.97) and in mills (1.20 vs 2.24). Top accident types at gold/silver mines: over-exertion, struck by objects, caught in or between objects, falling objects, falls to walkway
- Akshat chose to finish Question 1 completely (answer plus takeaway) before choosing Question 2
- Wrote `Documentation/Findings.md`, Question 1 section: answer table with days-away share, what changed 2015 to 2025 (hours +7.2%, all injuries -21.4%, days-away injuries -17.0%, rates -26.7% and -22.6%), the shape of the trend (decline to 2020, plateau 2020-2024, new low 2025), three leader takeaways (gains came before 2020; severity improving more slowly, days-away share 36.8% to 38.9%; benchmark with the definition attached), and caveats
- Question 1 answered through Claude Desktop (2026-12-08, about 14:30): all connectors off except msha-safety; Claude called describe_entities then read_records on InjuryRatesByYear and returned the table and five takeaways. Screenshots saved to `verification/claude_exchange_02_q1/` with a README checking every claim. All numbers correct; one claim slightly loose (days-away share "about 39% from 2021 on" is really 38-39%); one new observation adopted into Findings.md (days-away rate rose 2022-2024 while all-injury rate held flat)

## Step 19: Question 2 design (decided 2026-12-08)
- Akshat chose "Both, as one story": Part A, where gold and silver mines stand versus other metal/nonmetal mines by operating area; Part B, what drives their days-away injuries
- Script `sql/08_build_q2_segment_views.sql` creates:
  - `analytics.vw_MineCommodityGroup`: Gold (SIC 104100), Silver (104400), Other metal (incl. 11 platinum-group mines), Nonmetal, Stone, Sand and gravel, Unknown
  - `analytics.vw_SubunitNames`: readable operating-area names from the Definition Files
  - `analytics.vw_SegmentInjuryRates` (Part A): one row per year, commodity group and operating area with hours, injuries, days-away injuries, days lost and both rates. Full outer join keeps segments that have injuries but no hours row
  - `analytics.vw_InjuryDriversBySegment` (Part B): injury counts and days lost by year, commodity group, operating area, accident type, body part and days-away flag
  - Segment level only: no mine IDs, names, document numbers or narratives, so Claude cannot return single-mine results (exercise: keep results at industry or segment level)
  - Built-in checks: segment totals must add back to the Question 1 view every year; drivers totals must equal segment totals; Part A headline 2021-2025
- Rule for combining rows (also to go in the MCP descriptions): never average rates; sum counts and hours, then compute
- Independent reproduction written first: `verification/independent_q2_check.py`. Expected 2021-2025 headline (rate per 200,000 hours, all-injury / days-away):
  | Operating area | Gold and silver | Other metal/nonmetal |
  |---|---|---|
  | Underground (01) | 1.60 / 0.60 (37.5 M hours, 300 injuries, 113 days away) | 2.40 / 1.06 (69.3 M, 832, 367) |
  | Surface at underground mine (02) | 1.98 / 0.92 (11.9 M, 118, 55) | 4.01 / 1.56 (16.7 M, 335, 130) |
  | Strip, quarry, open pit (03) | 1.36 / 0.62 (55.2 M, 374, 170) | 1.85 / 0.75 (725.0 M, 6,696, 2,707) |
  | Mill or preparation plant (30) | 1.18 / 0.41 (33.6 M, 198, 69) | 2.04 / 0.72 (504.7 M, 5,153, 1,829) |

### Result of sql/08 (2026-12-08, 14:57): SUCCESS, first attempt, 4 seconds
- Check 1: no rows, so the segment view adds back exactly to the Question 1 view (hours, injuries, days-away) in every year 2015-2025
- Check 2: drivers 33,471 = segment 33,471 injuries; drivers 12,736 = segment 12,736 days-away
- Check 3: every value (hours, counts, both rates) for the 8 peer-group/operating-area rows matches the independent Python reproduction exactly

## Step 20: Expose the Question 2 views through the MCP server
Status: done (2026-12-08, 15:49), first attempt
Script: `mcp/03_add_q2_entities.ps1` adds SegmentInjuryRates and InjuryDrivers, read-only, with descriptions that tell Claude to sum counts and hours before computing a rate (never average rates), to report hours with any rate, and that InjuryDrivers has counts but no hours
- Result: both entities added with anonymous:read; `dab validate` "Config is valid" (same fields warning as before)
- Independent Part B expectation (verification/independent_q2_check.py), gold and silver days-away cases 2021-2025 = 419:
  - Accident types: Over-exertion NEC 78 (18.6%, 4,696 days lost); Over-exertion in lifting objects 50 (11.9%, 3,737); Fall to walkway or working surface 44 (10.5%, 2,590); Struck against a moving object 39 (9.3%, 2,914); Struck by falling object 34 (8.1%, 2,250); Caught in/under/between moving and stationary object 25 (6.0%, 1,422)
  - Body parts: knee 62 (14.8%); back 59 (14.1%); shoulders 50 (11.9%); ankle 29 (6.9%); fingers/thumb 28 (6.7%); multiple parts 27 (6.4%)
  - Takeaway: the two over-exertion types together are 30.5% of days-away cases; knee, back and shoulder are 40.8%

## Step 21: Question 2 answered through Claude Desktop (2026-12-08, about 16:00)
- New chat, only msha-safety enabled. Claude called describe_entities (2x), then 7 aggregate_records calls (sums of hours, all injuries, days-away injuries by peer group and operating area; days-away counts by accident type and body part; total 419; days lost by accident type), then a local calculation step for rates and shares
- Claude summed counts and hours before computing rates and said so, following the instruction placed in the entity description. This shows the descriptions steer tool use
- Every number matches the independent reproduction. Two wording issues: "about half" should be "nearly half (46%)"; the surface-at-underground recommendation is right on rate but not on volume
- Screens (20) and a claim-by-claim check saved to `verification/claude_exchange_03_q2/`
- New finding while checking (queried through the same MCP server, by commodity group): combining gold and silver hides a split. Underground silver runs 2.94 all-injury per 200,000 hours (7.5 M hours, 110 injuries), above other metal mines (2.72) and more than double underground gold (1.27). Also, "Other metal" is a fairer peer than the stone/sand-dominated "Other metal/nonmetal" group
- Findings.md Question 2 section written; checklist B4-B7 and D4 marked done

