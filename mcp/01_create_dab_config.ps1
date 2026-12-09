<#
=========================================================================
 01_create_dab_config.ps1
 Purpose : Create dab-config.json, the single file that tells Microsoft's
           SQL MCP Server (Data API builder) what Claude may see and do.
 Design  :
   - Connection string is NOT stored in the file. The file refers to an
     environment variable, so no machine names or credentials end up in
     the GitHub repo.
   - REST and GraphQL endpoints are turned off. Only MCP is on.
   - The create, update and delete MCP tools are turned off server-wide,
     and every entity is given "read" permission only. Two layers of
     read-only.
   - First entity: the Question 1 view. More entities are added later.
 Run from: anywhere (the script moves into its own folder first)
 Safe to re-run: yes (an existing dab-config.json is renamed, not deleted)
=========================================================================
#>
Set-Location $PSScriptRoot
$cfg = "dab-config.json"

if (Test-Path $cfg) {
    $backup = "dab-config.backup-" + (Get-Date -Format "yyyyMMdd_HHmmss") + ".json"
    Rename-Item $cfg $backup
    Write-Host "Existing config renamed to $backup"
}

Write-Host "`n--- 1. Create the config file ---"
dab init --database-type mssql --connection-string "@env('MSSQL_CONNECTION_STRING')" --host-mode Development --config $cfg

Write-Host "`n--- 2. Turn off REST and GraphQL, keep MCP on ---"
dab configure --runtime.rest.enabled false --config $cfg
dab configure --runtime.graphql.enabled false --config $cfg
dab configure --runtime.mcp.enabled true --config $cfg

Write-Host "`n--- 3. Turn off the MCP tools that change data ---"
dab configure --runtime.mcp.dml-tools.create-record false --config $cfg
dab configure --runtime.mcp.dml-tools.update-record false --config $cfg
dab configure --runtime.mcp.dml-tools.delete-record false --config $cfg

Write-Host "`n--- 4. Expose the Question 1 view, read-only ---"
dab add InjuryRatesByYear `
    --source "analytics.vw_InjuryRatesByYear" `
    --source.type view `
    --source.key-fields "CAL_YR" `
    --permissions "anonymous:read" `
    --description "Question 1 answer. One row per calendar year 2015-2025 for active U.S. metal/nonmetal mines (MSHA data). Columns: CAL_YR; ACTIVE_MINES (mines with operator hours > 0 that year); OPERATOR_HOURS (operator employee hours, the denominator); ALL_INJURIES (operator-employee injury reports with degree codes 01-06); DAYS_AWAY_INJURIES (degree codes 03 or 04); ALL_INJURY_RATE and DAYS_AWAY_RATE (count x 200,000 / OPERATOR_HOURS). Contractor injuries are excluded because the hours are operator-only." `
    --config $cfg

Write-Host "`n--- 5. Validate the config against the live database ---"
$env:MSSQL_CONNECTION_STRING = "Server=localhost;Database=MSHA_Safety;Trusted_Connection=True;TrustServerCertificate=True;Application Name=MSHA-MCP"
dab validate --config $cfg

Write-Host "`nDone. Config file: $(Resolve-Path $cfg)"
