[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$Editor,

    [string]$LogFile,

    [string]$BuildMethod = 'FrontierBuild.BuildWindows64',

    [string]$OutputRelativePath = 'Builds\ManaFrontier.exe',

    [switch]$SkipOutputVerification,

    [string]$SuccessLogPattern,

    [switch]$NoQuit
)

$ErrorActionPreference = 'Stop'

$projectRoot = Split-Path -Parent $PSScriptRoot
$outputExe = Join-Path $projectRoot $OutputRelativePath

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
    '-nographics'
)
if (-not $NoQuit) {
    $unityArgs += '-quit'
}
$unityArgs += @(
    '-projectPath', $projectRoot,
    '-executeMethod', $BuildMethod,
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

if (-not [string]::IsNullOrWhiteSpace($SuccessLogPattern)) {
    if (-not (Test-Path -LiteralPath $LogFile -PathType Leaf) -or
        -not (Select-String -LiteralPath $LogFile -Pattern $SuccessLogPattern -Quiet)) {
        Write-Host "[ERROR] Unity exited 0 but the expected success marker was not found: $SuccessLogPattern" -ForegroundColor Red
        if (Test-Path -LiteralPath $LogFile -PathType Leaf) {
            Get-Content -LiteralPath $LogFile -Tail 50
        }
        exit 1
    }
}

if ($SkipOutputVerification) {
    Write-Host "Unity editor method completed successfully: $BuildMethod" -ForegroundColor Green
    exit 0
}

if (-not (Test-Path -LiteralPath $outputExe -PathType Leaf)) {
    Write-Error "Unity exited 0, but expected build output is missing: $outputExe"
    exit 1
}

$builtExe = Get-Item -LiteralPath $outputExe
if ($builtExe.Length -eq 0) {
    Write-Error "Build output exists but is empty: $outputExe"
    exit 1
}

Write-Host "Build succeeded: $outputExe ($($builtExe.Length) bytes)" -ForegroundColor Green
exit 0
