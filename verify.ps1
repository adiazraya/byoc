# Preflight check for the BYOC lab (Windows PowerShell 5.1 or PowerShell 7).
#
# Usage, from the repository root, after `. .\env.ps1`:
#     .\verify.ps1                       # checks the org alias byoc-org
#     .\verify.ps1 -OrgAlias my-alias    # checks a different alias
#
# Read-only: it changes nothing on your machine or in your org.

param([string]$OrgAlias = 'byoc-org')

$MinSf = [version]'2.130.9'
$MinPlugin = [version]'2.0.0'   # 2.0.0 renamed the --cpu-size values to Standard_L/XL/2XL/4XL; the docs use them
$RepoVenv = Join-Path $PSScriptRoot '.venv'
$script:Fails = 0

function Pass([string]$Msg) { Write-Host "  [PASS] $Msg" -ForegroundColor Green }
function Fail([string]$Msg, [string]$Fix) {
    Write-Host "  [FAIL] $Msg" -ForegroundColor Red
    Write-Host "         -> $Fix"
    $script:Fails++
}
function Strip-Ansi([string]$Text) { $Text -replace "$([char]27)\[[0-9;]*m", '' }

Write-Host "BYOC lab preflight (org alias: $OrgAlias)`n"

# 1. Git
if (Get-Command git -ErrorAction SilentlyContinue) { Pass ("Git " + ((git --version) -replace '^git version\s*', '')) }
else { Fail 'Git not found' 'Install it, then open a new terminal (docs/01-setup.md, Step 1)' }

# 2. Salesforce CLI
if (Get-Command sf -ErrorAction SilentlyContinue) {
    $sfOut = Strip-Ansi ((sf --version 2>$null) -join ' ')
    if ($sfOut -match '@salesforce/cli/(\d+\.\d+\.\d+)') {
        $sfVer = [version]$Matches[1]
        if ($sfVer -ge $MinSf) { Pass "Salesforce CLI $sfVer (>= $MinSf)" }
        else { Fail "Salesforce CLI $sfVer (need >= $MinSf)" 'Run: sf update   (docs/01-setup.md, Step 2)' }
    } else { Fail 'Could not read the Salesforce CLI version' 'Run: sf --version' }
} else {
    Fail 'Salesforce CLI not found' 'Install it, then open a new terminal (docs/01-setup.md, Step 2)'
}

# 3. Code Extension plugin
$pluginLine = (Strip-Ansi ((sf plugins 2>$null) -join "`n")) -split "`n" |
    Where-Object { $_ -match '^data-code-extension\s+(\d+\.\d+\.\d+)' } | Select-Object -First 1
if ($pluginLine -and ($pluginLine -match '^data-code-extension\s+(\d+\.\d+\.\d+)')) {
    $pv = [version]$Matches[1]
    if ($pv -ge $MinPlugin) { Pass "Code Extension plugin $pv (>= $MinPlugin)" }
    else { Fail "Code Extension plugin $pv (need >= $MinPlugin)" 'Run: sf plugins install @salesforce/plugin-data-code-extension   (docs/01-setup.md, Step 4)' }
} else {
    Fail 'Code Extension plugin not installed' 'Run: sf plugins install @salesforce/plugin-data-code-extension   (docs/01-setup.md, Step 4)'
}

# 4. Python 3.11 active. The plugin tries python3 first, then python, so check both.
foreach ($cmd in 'python3', 'python') {
    $exe = Get-Command $cmd -ErrorAction SilentlyContinue
    if (-not $exe) { Fail "$cmd not found" 'Run: . .\env.ps1   (docs/01-setup.md, Part B)'; continue }
    $out = (& $cmd --version 2>&1) -join ' '
    if ($out -match 'Python 3\.11\.\d+') { Pass "$cmd is $($Matches[0]) ($($exe.Source))" }
    else { Fail "$cmd reports '$out' (need exactly 3.11)" 'Run: . .\env.ps1 ; also disable the python/python3 App execution aliases (docs/01-setup.md, Step 6)' }
}

# 5. The shared venv at the repository root is active
$activeVenv = if ($env:VIRTUAL_ENV) { (Resolve-Path $env:VIRTUAL_ENV -ErrorAction SilentlyContinue).Path } else { $null }
$expectedVenv = (Resolve-Path $RepoVenv -ErrorAction SilentlyContinue).Path
if ($activeVenv -and $expectedVenv -and ($activeVenv -eq $expectedVenv)) { Pass "Shared venv active: $activeVenv" }
elseif ($env:VIRTUAL_ENV) { Fail "A different venv is active: $env:VIRTUAL_ENV" "Run: deactivate; . .\env.ps1   (the lab uses $RepoVenv)" }
else { Fail 'No venv active' 'Run: . .\env.ps1' }

# 6. pip inside the venv
python -m pip --version *> $null
if ($LASTEXITCODE -eq 0) { Pass 'pip available in the active Python' }
else { Fail 'pip missing from the active Python' 'Run: uv pip install pip   (or recreate the venv at the repo root with --seed)' }

# 7. SDK installed
$sdk = (python -m pip show salesforce-data-customcode 2>$null) | Where-Object { $_ -like 'Version:*' }
if ($sdk) { Pass ("salesforce-data-customcode " + ($sdk -replace 'Version:\s*', '') + ' installed') }
else { Fail 'salesforce-data-customcode not installed in the active Python' 'Run: uv pip install -r requirements-dev.txt   (docs/01-setup.md, Step 7)' }

# 8. pipreqs (scan calls it to detect imports for requirements.txt)
if (Get-Command pipreqs -ErrorAction SilentlyContinue) { Pass "pipreqs available (needed by 'scan')" }
else { Fail 'pipreqs not found' "Run: uv pip install -r requirements-dev.txt   (or use 'scan --no-requirements')" }

# 8b. pipreqs >= 0.6 with a plugin < 2.0.1 makes 'scan' write the SDK into requirements.txt
$pr = (python -m pip show pipreqs 2>$null) | Where-Object { $_ -like 'Version:*' }
if ($pr) {
    $prVer = [version](($pr -replace 'Version:\s*', '').Trim())
    $plugOk = ($pv -and ($pv -ge [version]'2.0.1'))
    if ($prVer -ge [version]'0.6.0' -and -not $plugOk) {
        Fail "pipreqs $prVer with plugin ${pv}: 'scan' will add salesforce-data-customcode to requirements.txt and 'zip' will fail" 'Run: uv pip install -r requirements-dev.txt   (pins pipreqs<0.6), or upgrade the plugin to >= 2.0.1'
    } else { Pass "pipreqs $prVer works with plugin $pv" }
}

# 8c. No use case lists packages in requirements.txt (the lab's code needs none; the runtime provides the SDK)
$nonEmpty = @(Get-ChildItem (Join-Path $PSScriptRoot 'use-cases') -Directory -ErrorAction SilentlyContinue | ForEach-Object {
    $req = Join-Path $_.FullName 'requirements.txt'
    if ((Test-Path $req) -and (Get-Content $req | Where-Object { $_ -notmatch '^\s*(#|$)' })) { "use-cases\$($_.Name)\requirements.txt" }
})
if ($nonEmpty.Count -eq 0) { Pass 'Use case requirements.txt files are empty (no dependency build needed)' }
else { Fail ("requirements.txt lists packages in: " + ($nonEmpty -join ', ')) 'Delete the package lines (e.g. salesforce-data-customcode); keep only the comment line' }

# 9. Java 17 on JAVA_HOME
$javaExe = if ($env:JAVA_HOME) { Join-Path $env:JAVA_HOME 'bin\java.exe' } else { $null }
if ($javaExe -and (Test-Path $javaExe)) {
    $jv = ((& $javaExe -version 2>&1) | Select-Object -First 1) -as [string]
    if ($jv -match '"17[.\d_]*"') { Pass "JAVA_HOME is Java 17 ($env:JAVA_HOME)" }
    else { Fail "JAVA_HOME points to '$jv' (need 17)" 'Run: . .\env.ps1   (docs/01-setup.md, Step 8)' }
} else {
    Fail 'JAVA_HOME not set or not a JDK' 'Run: . .\env.ps1   (docs/01-setup.md, Step 8 and Part B)'
}

# 10. Org alias authorized and connected
$orgJson = (sf org display --target-org $OrgAlias --json 2>$null) -join "`n"
try { $org = $orgJson | ConvertFrom-Json } catch { $org = $null }
if ($org -and $org.status -eq 0 -and $org.result.connectedStatus -eq 'Connected') {
    Pass "Org alias '$OrgAlias' is connected"
} else {
    $st = if ($org -and $org.result) { $org.result.connectedStatus } else { 'not authorized' }
    Fail "Org alias '$OrgAlias' is $st" "Run: sf org login web --alias $OrgAlias   (docs/02-authorize-org.md)"
}

Write-Host ''
if ($script:Fails -eq 0) {
    Write-Host 'All checks passed. Continue with a use case (README, Part 2).' -ForegroundColor Green
    exit 0
}
Write-Host "$($script:Fails) check(s) failed. Fix them and run .\verify.ps1 again." -ForegroundColor Yellow
exit 1
