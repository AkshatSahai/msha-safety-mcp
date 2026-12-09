<#
=========================================================================
 03_add_q2_entities.ps1
 Purpose : Expose the two Question 2 views to Claude through the SQL MCP
           Server, read-only, with descriptions that tell Claude how to
           use them correctly.
   SegmentInjuryRates  = analytics.vw_SegmentInjuryRates   (Part A)
   InjuryDrivers       = analytics.vw_InjuryDriversBySegment (Part B)
 Both are segment level only: no mine IDs, names or report numbers.
 Safe to re-run: yes (an entity that already exists is skipped)
=========================================================================
#>
Set-Location $PSScriptRoot
$cfg = "dab-config.json"
$existing = (Get-Content $cfg -Raw | ConvertFrom-Json).entities.PSObject.Properties.Name

if ($existing -notcontains "SegmentInjuryRates") {
    Write-Host "`n--- Add SegmentInjuryRates (Question 2, Part A) ---"
    dab add SegmentInjuryRates `
        --source "analytics.vw_SegmentInjuryRates" `
        --source.type view `
        --source.key-fields "CAL_YR,COMMODITY_GROUP,SUBUNIT_CD" `
        --permissions "anonymous:read" `
        --description "Question 2 Part A. Injury rates by year (2015-2025), commodity group and operating area for active U.S. metal/nonmetal mines, same rules as InjuryRatesByYear (operator employees only; all injuries = degree codes 01-06; days away = 03 or 04). One row per CAL_YR + COMMODITY_GROUP + SUBUNIT_CD. COMMODITY_GROUP: Gold, Silver, Other metal, Nonmetal, Stone, Sand and gravel, Unknown. PEER_GROUP: 'Gold and silver' or 'Other metal/nonmetal'. SUBUNIT_NAME is the operating area (Underground; Surface at underground mine; Strip, quarry, open pit; Mill or preparation plant; Office workers at mine site; others). Columns: OPERATOR_HOURS, ALL_INJURIES, DAYS_AWAY_INJURIES, DAYS_LOST_DAYS_AWAY_CASES, ALL_INJURY_RATE, DAYS_AWAY_RATE (per 200,000 hours). IMPORTANT: to combine rows (several years, groups or areas) NEVER average the rate columns. Use aggregate_records to SUM ALL_INJURIES, DAYS_AWAY_INJURIES and OPERATOR_HOURS for the same grouping, then compute rate = count x 200,000 / hours. Rows with very few hours give unstable rates; report the hours alongside any rate." `
        --config $cfg
} else { Write-Host "SegmentInjuryRates already exists; skipped." }

if ($existing -notcontains "InjuryDrivers") {
    Write-Host "`n--- Add InjuryDrivers (Question 2, Part B) ---"
    dab add InjuryDrivers `
        --source "analytics.vw_InjuryDriversBySegment" `
        --source.type view `
        --source.key-fields "CAL_YR,COMMODITY_GROUP,SUBUNIT_CD,ACCIDENT_TYPE,INJ_BODY_PART,IS_DAYS_AWAY" `
        --permissions "anonymous:read" `
        --description "Question 2 Part B. What drives injuries. Counts of qualifying operator-employee injuries (degree codes 01-06) at active U.S. metal/nonmetal mines, 2015-2025, by CAL_YR, COMMODITY_GROUP, PEER_GROUP ('Gold and silver' or 'Other metal/nonmetal'), SUBUNIT_CD / SUBUNIT_NAME (operating area), ACCIDENT_TYPE (MSHA accident type, e.g. Over-exertion, Struck by falling object), INJ_BODY_PART and IS_DAYS_AWAY (1 = days-away case, degree code 03 or 04). Columns: INJURY_COUNT and DAYS_LOST (days away from work, summed for days-away cases only). Use aggregate_records with function sum on INJURY_COUNT or DAYS_LOST, grouped by ACCIDENT_TYPE or INJ_BODY_PART, and filter, for example PEER_GROUP eq 'Gold and silver' and IS_DAYS_AWAY eq 1. Contains no hours, so it gives counts and shares, not rates; for rates use SegmentInjuryRates." `
        --config $cfg
} else { Write-Host "InjuryDrivers already exists; skipped." }

Write-Host "`n--- Validate ---"
$env:MSSQL_CONNECTION_STRING = "Server=localhost;Database=MSHA_Safety;Trusted_Connection=True;TrustServerCertificate=True;Application Name=MSHA-MCP"
dab validate --config $cfg
Write-Host "`nDone. Fully quit Claude Desktop (system tray icon > Quit) and reopen it so the server reloads."
