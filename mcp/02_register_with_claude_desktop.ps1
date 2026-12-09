<#
=========================================================================
 02_register_with_claude_desktop.ps1
 Purpose : Tell Claude Desktop how to start the MSHA SQL MCP Server.
 What it does:
   - Finds Claude Desktop's config file (claude_desktop_config.json)
   - Backs it up (copy with a timestamp), so nothing is lost
   - Adds ONE entry, "msha-safety", under mcpServers, keeping every
     other setting in the file exactly as it was
   - The entry tells Claude Desktop to run:
       dab start --mcp-stdio role:anonymous --log-level Error --config <this folder>\dab-config.json
     and passes the connection string as an environment variable
 No personal paths are typed into this script: they are worked out from
 the script's own folder and the current Windows user.
 Safe to re-run: yes (the entry is replaced, not duplicated)
=========================================================================
#>
$ErrorActionPreference = "Stop"

# 1. The pieces of the entry
#    v2: ask Windows where the dab command actually lives (v1 assumed
#    %USERPROFILE%\.dotnet\tools\dab.exe and that path did not exist)
$dabCmd    = Get-Command dab -ErrorAction SilentlyContinue
$dabExe    = if ($dabCmd) { $dabCmd.Source } else { Join-Path $env:USERPROFILE ".dotnet\tools\dab.exe" }
Write-Host "dab command found at: $dabExe"
$dabConfig = Join-Path $PSScriptRoot "dab-config.json"
$connStr   = "Server=localhost;Database=MSHA_Safety;Trusted_Connection=True;TrustServerCertificate=True;Application Name=MSHA-MCP"

if (-not (Test-Path $dabExe))    { throw "dab.exe not found at $dabExe. Install it with: dotnet tool install --global Microsoft.DataApiBuilder" }
if (-not (Test-Path $dabConfig)) { throw "dab-config.json not found at $dabConfig. Run 01_create_dab_config.ps1 first." }

# 2. Find Claude Desktop's config folder(s).
#    Standard install: %APPDATA%\Claude
#    Microsoft Store install: %LOCALAPPDATA%\Packages\Claude_*\LocalCache\Roaming\Claude
$folders = @()
$std = Join-Path $env:APPDATA "Claude"
if (Test-Path $std) { $folders += $std }
$store = Get-ChildItem (Join-Path $env:LOCALAPPDATA "Packages") -Directory -Filter "Claude_*" -ErrorAction SilentlyContinue |
         ForEach-Object { Join-Path $_.FullName "LocalCache\Roaming\Claude" } |
         Where-Object { Test-Path $_ }
if ($store) { $folders += $store }
#    v3: newer Claude Desktop builds keep their live config in
#    %LOCALAPPDATA%\Claude-Data\claude_<id>  (found on this laptop, Claude 18.35363)
$data = Get-ChildItem (Join-Path $env:LOCALAPPDATA "Claude-Data") -Directory -Filter "claude_*" -ErrorAction SilentlyContinue |
        Where-Object { Test-Path (Join-Path $_.FullName "claude_desktop_config.json") } |
        ForEach-Object { $_.FullName }
if ($data) { $folders += $data }
if ($folders.Count -eq 0) { New-Item -ItemType Directory -Path $std -Force | Out-Null; $folders += $std }

foreach ($folder in $folders) {
    $file = Join-Path $folder "claude_desktop_config.json"
    Write-Host "`nClaude Desktop config: $file"

    # 3. Read the existing file (or start empty) and back it up
    if (Test-Path $file) {
        $backup = $file -replace "\.json$", (".backup-" + (Get-Date -Format "yyyyMMdd_HHmmss") + ".json")
        Copy-Item $file $backup
        Write-Host "Backup saved: $backup"
        $raw = Get-Content $file -Raw
        if ([string]::IsNullOrWhiteSpace($raw)) { $json = [pscustomobject]@{} } else { $json = $raw | ConvertFrom-Json }
    } else {
        Write-Host "No config file yet; creating one."
        $json = [pscustomobject]@{}
    }

    # 4. Add or replace the msha-safety entry, keep everything else
    if (-not ($json.PSObject.Properties.Name -contains "mcpServers")) {
        $json | Add-Member -NotePropertyName "mcpServers" -NotePropertyValue ([pscustomobject]@{})
    }
    $entry = [pscustomobject]@{
        command = $dabExe
        # v4: DAB 2.1.7 spells the option --log-level (Microsoft's quickstart shows
        # --loglevel, which this version rejects as unknown and exits)
        args    = @("start", "--mcp-stdio", "role:anonymous", "--log-level", "Error", "--config", $dabConfig)
        env     = [pscustomobject]@{ MSSQL_CONNECTION_STRING = $connStr }
    }
    if ($json.mcpServers.PSObject.Properties.Name -contains "msha-safety") {
        $json.mcpServers."msha-safety" = $entry
    } else {
        $json.mcpServers | Add-Member -NotePropertyName "msha-safety" -NotePropertyValue $entry
    }

    # 5. Write back as UTF-8 WITHOUT a byte-order mark (Claude Desktop needs plain JSON)
    $out = $json | ConvertTo-Json -Depth 20
    [System.IO.File]::WriteAllText($file, $out, (New-Object System.Text.UTF8Encoding $false))
    Write-Host "Added server 'msha-safety'. Servers now in this file: $(( $json.mcpServers.PSObject.Properties.Name ) -join ', ')"
}

Write-Host "`nDone. Now fully quit Claude Desktop (system tray icon > Quit) and open it again."
