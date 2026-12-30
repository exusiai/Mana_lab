[CmdletBinding()]
param(
    [string]$Editor = 'G:\subshaft\Unity\6000.7.1f1\Editor\Unity.exe',
    [string]$LogFile
)

$ErrorActionPreference = 'Stop'
$projectRoot = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..\..')).Path
$sharedRunner = Join-Path $projectRoot 'Tools\build.ps1'
$gameScript = Join-Path $projectRoot 'Assets\ManalabLocal\Runtime\LocalDemo3DGame.cs'
$editorScript = Join-Path $projectRoot 'Assets\Editor\Manalab3DBuild.cs'

function Stop-Build {
    param([string]$Message)
    Write-Host "[ERROR] $Message" -ForegroundColor Red
    exit 1
}

if (-not (Test-Path -LiteralPath $Editor -PathType Leaf)) {
    Stop-Build "Unity Editor executable not found: $Editor"
}
if (-not (Test-Path -LiteralPath $sharedRunner -PathType Leaf)) {
    Stop-Build "Shared Unity build runner is missing: $sharedRunner"
}
if (-not (Test-Path -LiteralPath $editorScript -PathType Leaf)) {
    Stop-Build "Dedicated 3D build entry is missing: $editorScript"
}
if (-not (Test-Path -LiteralPath $gameScript -PathType Leaf)) {
    Stop-Build "3D game component script is missing: $gameScript"
}

$editorProcesses = @(Get-CimInstance Win32_Process -Filter "name='Unity.exe'" -ErrorAction Stop)
$occupied = @($editorProcesses | Where-Object {
    $_.CommandLine -and $_.CommandLine.IndexOf($projectRoot, [StringComparison]::OrdinalIgnoreCase) -ge 0
})
if ($occupied.Count -gt 0) {
    $ids = ($occupied | ForEach-Object { $_.ProcessId }) -join ', '
    Stop-Build "Project appears open in Unity process(es) $ids. Close it normally first; this script will not stop processes."
}

if ([string]::IsNullOrWhiteSpace($LogFile)) {
    $LogFile = Join-Path $projectRoot 'Logs\Manalab3D\build.log'
}
$logParent = Split-Path -Parent $LogFile
if (-not [string]::IsNullOrWhiteSpace($logParent) -and -not (Test-Path -LiteralPath $logParent -PathType Container)) {
    New-Item -ItemType Directory -Path $logParent -Force | Out-Null
}

Write-Host "Building the isolated 3D local demo."
Write-Host "  Editor : $Editor"
Write-Host "  Project: $projectRoot"
Write-Host "  Scene  : Assets\Manalab3D\Scenes\Manalab3D.unity"
Write-Host "  Output : Builds\Manalab3D\Manalab3D.exe"
Write-Host "  Log    : $LogFile"

& $sharedRunner `
    -Editor $Editor `
    -LogFile $LogFile `
    -BuildMethod 'Manalab3DBuild.BuildWindows64' `
    -OutputRelativePath 'Builds\Manalab3D\Manalab3D.exe' `
    -SuccessLogPattern 'MANALAB_3D_BUILD_SUCCESS:'
$runnerSucceeded = $?
$runnerExitCode = $LASTEXITCODE
if (-not $runnerSucceeded) {
    if ($runnerExitCode -gt 0) { exit $runnerExitCode }
    exit 1
}
