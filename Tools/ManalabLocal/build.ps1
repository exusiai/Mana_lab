[CmdletBinding()]
param(
    [string]$Editor = 'G:\subshaft\Unity\6000.7.1f1\Editor\Unity.exe',
    [string]$LogFile
)

$ErrorActionPreference = 'Stop'
$projectRoot = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..\..')).Path
$expectedExe = Join-Path $projectRoot 'Builds\ManalabLocal\ManalabLocal.exe'
$sharedBuildScript = Join-Path $projectRoot 'Tools\build.ps1'

function Stop-Build {
    param([string]$Message)
    Write-Host "[ERROR] $Message" -ForegroundColor Red
    exit 1
}

if (-not (Test-Path -LiteralPath $Editor -PathType Leaf)) {
    Stop-Build "Unity Editor executable not found: $Editor"
}

$editorProcesses = @(Get-CimInstance Win32_Process -Filter "name='Unity.exe'" -ErrorAction Stop)
$occupied = @($editorProcesses | Where-Object {
    $_.CommandLine -and $_.CommandLine.IndexOf($projectRoot, [StringComparison]::OrdinalIgnoreCase) -ge 0
})
if ($occupied.Count -gt 0) {
    $ids = ($occupied | ForEach-Object { $_.ProcessId }) -join ', '
    Stop-Build "Project appears open in Unity process(es) $ids. Close the project normally before building; this script will not stop processes."
}

$editorScript = Join-Path $projectRoot 'Assets\Editor\ManalabLocalBuild.cs'
if (-not (Test-Path -LiteralPath $editorScript -PathType Leaf)) {
    Stop-Build "Dedicated local build entry is missing: $editorScript"
}
if (-not (Test-Path -LiteralPath $sharedBuildScript -PathType Leaf)) {
    Stop-Build "Shared Unity build runner is missing: $sharedBuildScript"
}

$sceneFolder = Join-Path $projectRoot 'Assets\ManalabLocal\Scenes'
$scenes = @()
if (Test-Path -LiteralPath $sceneFolder -PathType Container) {
    $scenes = @(Get-ChildItem -LiteralPath $sceneFolder -Filter '*.unity' -File -Recurse)
}
if ($scenes.Count -gt 1) {
    Stop-Build "Expected at most one local-demo scene under $sceneFolder; found $($scenes.Count)."
}

if ([string]::IsNullOrWhiteSpace($LogFile)) {
    $LogFile = Join-Path $projectRoot 'Logs\ManalabLocal\build.log'
}
$logParent = Split-Path -Parent $LogFile
if (-not [string]::IsNullOrWhiteSpace($logParent) -and -not (Test-Path -LiteralPath $logParent -PathType Container)) {
    New-Item -ItemType Directory -Path $logParent -Force | Out-Null
}

Write-Host "Building the independent Manalab local demo."
Write-Host "  Editor : $Editor"
Write-Host "  Project: $projectRoot"
Write-Host "  Scene  : $(if ($scenes.Count -eq 1) { $scenes[0].FullName } else { 'will be created by the Editor entry point' })"
Write-Host "  Output : $expectedExe"
Write-Host "  Log    : $LogFile"

& $sharedBuildScript `
    -Editor $Editor `
    -LogFile $LogFile `
    -BuildMethod 'ManalabLocalBuild.BuildWindows64' `
    -OutputRelativePath 'Builds\ManalabLocal\ManalabLocal.exe' `
    -SuccessLogPattern 'MANALAB_LOCAL_BUILD_SUCCESS:'
$runnerSucceeded = $?
$runnerExitCode = $LASTEXITCODE
if (-not $runnerSucceeded) {
    if ($runnerExitCode -gt 0) { exit $runnerExitCode }
    exit 1
}
