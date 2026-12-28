[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$Editor,

    [string]$LogFile
)

$ErrorActionPreference = 'Stop'

$projectRoot = Split-Path -Parent $PSScriptRoot
$outputExe = Join-Path $projectRoot 'Builds\ManaFrontier.exe'

if (-not (Test-Path -LiteralPath $Editor -PathType Leaf)) {
    Write-Error "Unity Editor executable not found at: $Editor"
    exit 1
}

if ([string]::IsNullOrWhiteSpace($LogFile)) {
    $logsDir = Join-Path $projectRoot 'Logs'
    if (-not (Test-Path -LiteralPath $logsDir -PathType Container)) {
        New-Item -ItemType Directory -Path $logsDir -Force | Out-Null
    }
    $LogFile = Join-Path $logsDir 'build.log'
} else {
    $logParent = Split-Path -Parent $LogFile
    if (-not [string]::IsNullOrWhiteSpace($logParent) -and -not (Test-Path -LiteralPath $logParent -PathType Container)) {
        New-Item -ItemType Directory -Path $logParent -Force | Out-Null
    }
}

$unityArgs = @(
    '-batchmode',
    '-nographics',
    '-quit',
    '-projectPath', $projectRoot,
    '-executeMethod', 'FrontierBuild.BuildWindows64',
    '-logFile', $LogFile
)

Write-Host "Running Unity batchmode build..."
Write-Host "  Editor : $Editor"
Write-Host "  Project: $projectRoot"
Write-Host "  LogFile: $LogFile"

& $Editor @unityArgs | Out-Host
$exitCode = $LASTEXITCODE

if ($exitCode -ne 0) {
    Write-Host "Unity exited with code $exitCode." -ForegroundColor Red
    if (Test-Path -LiteralPath $LogFile -PathType Leaf) {
        Write-Host "--- Last 30 lines of $LogFile ---" -ForegroundColor Yellow
        Get-Content -LiteralPath $LogFile -Tail 30
    }
    exit $exitCode
}

if (-not (Test-Path -LiteralPath $outputExe -PathType Leaf)) {
    Write-Error "Unity exited 0, but expected build output is missing: $outputExe"
    exit 1
}

Write-Host "Build succeeded: $outputExe" -ForegroundColor Green
exit 0
