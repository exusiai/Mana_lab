[CmdletBinding()]
param(
    [string]$Editor = 'G:\subshaft\Unity\6000.7.1f1\Editor\Unity.exe',
    [string]$LogFile
)

$ErrorActionPreference = 'Stop'
$projectRoot = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..\..')).Path
$sharedRunner = Join-Path $projectRoot 'Tools\build.ps1'
$legacyScene = Join-Path $projectRoot 'Assets\Scenes\Ruins.unity'

function Stop-Validation {
    param([string]$Message)
    Write-Host "[ERROR] $Message" -ForegroundColor Red
    exit 1
}

if (-not (Test-Path -LiteralPath $Editor -PathType Leaf)) {
    Stop-Validation "Unity Editor executable not found: $Editor"
}
if (-not (Test-Path -LiteralPath $sharedRunner -PathType Leaf)) {
    Stop-Validation "Shared Unity runner is missing: $sharedRunner"
}
if (-not (Test-Path -LiteralPath $legacyScene -PathType Leaf)) {
    Stop-Validation "Legacy Ruins scene is missing: $legacyScene"
}

$editorProcesses = @(Get-CimInstance Win32_Process -Filter "name='Unity.exe'" -ErrorAction Stop)
$occupied = @($editorProcesses | Where-Object {
    $_.CommandLine -and $_.CommandLine.IndexOf($projectRoot, [StringComparison]::OrdinalIgnoreCase) -ge 0
})
if ($occupied.Count -gt 0) {
    $ids = ($occupied | ForEach-Object { $_.ProcessId }) -join ', '
    Stop-Validation "Project appears open in Unity process(es) $ids. Close it normally first; this script will not stop processes."
}

if ([string]::IsNullOrWhiteSpace($LogFile)) {
    $LogFile = Join-Path $projectRoot 'Logs\Manalab3D\ruins-isolation.log'
}
$logParent = Split-Path -Parent $LogFile
if (-not [string]::IsNullOrWhiteSpace($logParent) -and -not (Test-Path -LiteralPath $logParent -PathType Container)) {
    New-Item -ItemType Directory -Path $logParent -Force | Out-Null
}

Write-Host "Checking the old Ruins scene for either local demo component."
Write-Host "  Editor : $Editor"
Write-Host "  Scene  : $legacyScene"
Write-Host "  Log    : $LogFile"

& $sharedRunner `
    -Editor $Editor `
    -LogFile $LogFile `
    -BuildMethod 'Manalab3DBuild.ValidateRuinsIsolation' `
    -SkipOutputVerification `
    -NoQuit `
    -SuccessLogPattern 'MANALAB_3D_RUINS_ISOLATION_PASS:'
$runnerSucceeded = $?
$runnerExitCode = $LASTEXITCODE
if (-not $runnerSucceeded) {
    if ($runnerExitCode -gt 0) { exit $runnerExitCode }
    exit 1
}
