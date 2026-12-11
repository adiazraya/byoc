# Show the Data 360 logs of a deployed Code Extension (Windows PowerShell 5.1 or PowerShell 7).
#
# Usage:
#     .\logs.ps1 -Name <code-extension-name> [-OrgAlias byoc-org] [-AllRuns] [-ErrorsOnly]
#
#   -Name        The --name you deployed with, e.g. geolocation_callout_demo
#   -OrgAlias    Defaults to byoc-org
#   -AllRuns     Show every run, not only the most recent one
#   -ErrorsOnly  Show only lines that look like errors
#
# Read-only: it runs one query against the DataCustomCodeLogs__dll DLO.

param(
    [Parameter(Mandatory = $true)][string]$Name,
    [string]$OrgAlias = 'byoc-org',
    [switch]$AllRuns,
    [switch]$ErrorsOnly
)

if ($Name -match "['`"]") { Write-Host "Invalid name: $Name" -ForegroundColor Red; exit 1 }

$sql = "SELECT `"Timestamp__c`", `"ExecutionId__c`", `"Message__c`" FROM `"DataCustomCodeLogs__dll`" " +
       "WHERE `"DataCustomCodeName__c`" = '$Name' ORDER BY `"Timestamp__c`" ASC LIMIT 2000"
$body = New-TemporaryFile
@{ sql = $sql } | ConvertTo-Json -Compress | Set-Content -Path $body -Encoding ascii

try {
    $raw = (sf api request rest "/services/data/v63.0/ssot/query-sql?dataspace=default" --method POST --body "@$body" --target-org $OrgAlias 2>$null) -join "`n"
} finally {
    Remove-Item $body -ErrorAction SilentlyContinue
}
if (-not $raw) { Write-Host "The query failed. Check the org alias ('$OrgAlias') with: sf org display --target-org $OrgAlias" -ForegroundColor Red; exit 1 }

try { $data = $raw | ConvertFrom-Json } catch { Write-Host "Unexpected response: $($raw.Substring(0, [Math]::Min(500, $raw.Length)))"; exit 1 }
if ($data -is [array]) { Write-Host ("Query error: " + $data[0].message) -ForegroundColor Red; exit 1 }

$rows = @($data.data)
if ($rows.Count -eq 0) {
    Write-Host "No log lines for '$Name' in '$OrgAlias'. Check the name (it's the --name you deployed with),"
    Write-Host "and that the run has finished: logs can take a few minutes to appear."
    exit 0
}

$runs = @(); foreach ($r in $rows) { if ($runs -notcontains $r[1]) { $runs += $r[1] } }
if (-not $AllRuns) { $rows = @($rows | Where-Object { $_[1] -eq $runs[-1] }) }

$which = if ($AllRuns) { 'all runs' } else { "the latest ($($runs[-1]))" }
$suffix = if ($ErrorsOnly) { ', errors only' } else { '' }
Write-Host "Code Extension '$Name' in '$OrgAlias': $($runs.Count) run(s) logged; showing $which$suffix`n"

$noise = @('^', '~', '.', ':', '')
$pattern = 'error|exception|traceback|failed|warning|file "entrypoint\.py"'
$current = $null; $shown = 0
foreach ($r in $rows) {
    $text = ([string]$r[2]).Trim()
    if ($noise -contains $text) { continue }
    if ($ErrorsOnly -and ($text -notmatch $pattern)) { continue }
    if ($AllRuns -and $r[1] -ne $current) { Write-Host "=== run $($r[1])"; $current = $r[1] }
    $ts = ([string]$r[0]).Substring(0, [Math]::Min(19, ([string]$r[0]).Length)).Replace('T', ' ')
    Write-Host "$ts  $text"
    $shown++
}
if ($shown -eq 0) { Write-Host '(no matching lines)' }
