[CmdletBinding()]
param([int]$TimeoutSeconds = 120)
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..\..')).Path
$player = Join-Path $root 'Builds\ManaFrontierExpanded\ManaFrontierExpanded.exe'
if (-not (Test-Path -LiteralPath $player -PathType Leaf)) { throw "Expanded Player is missing." }
$existing = @(Get-CimInstance Win32_Process -Filter "name='ManaFrontierExpanded.exe'")
if ($existing.Count -gt 0) { throw "Expanded Player already running; no existing processes were touched." }
$runId = [DateTime]::Now.ToString('yyyyMMdd-HHmmss') + '-' + [Guid]::NewGuid().ToString('N').Substring(0,8)
$folder = Join-Path $root "Logs\ManaFrontierExpanded\Player-$runId"
if (Test-Path -LiteralPath $folder) { throw "Capture directory already exists." }
[void](New-Item -ItemType Directory -Path $folder)
$log = Join-Path $folder 'player.log'
$image = Join-Path $folder 'river-player.png'
$arguments = '-logFile "{0}" -frontierRiverPreview -frontierRiverCapture "{1}" -frontierRiverCaptureExit' -f $log, $image
$process = Start-Process -FilePath $player -ArgumentList $arguments -PassThru
if (-not $process.WaitForExit($TimeoutSeconds * 1000)) {
    throw "Player did not self-exit in time. Its test PID $($process.Id) was left untouched."
}
if ($process.ExitCode -ne 0) { throw "Player failed with exit code $($process.ExitCode)." }
$content = Get-Content -LiteralPath $log -Raw -Encoding UTF8
foreach ($marker in @('FrontierRiverPreviewReady=true', 'FrontierRiverCaptureReady=true')) {
    if (-not $content.Contains($marker)) { throw "Player did not report $marker; see its dedicated log." }
}
if ($content -match '(?m)^(NullReferenceException|InvalidOperationException|ArgumentException|DllNotFoundException|Unhandled Exception)') {
    throw "Player logged a runtime exception; inspect its dedicated log."
}
if (-not (Test-Path -LiteralPath $image -PathType Leaf) -or
    (Get-Item -LiteralPath $image).Length -eq 0) { throw "Player did not save its own rendered screenshot." }
$loadedStatus = [regex]::Match($content, 'LocalMagePackageLoaded=(true|false)')
if (-not $loadedStatus.Success) { throw "Player did not report its local character loading boolean." }
Write-Host "[PASS] Player navigated to the river, rendered its own screenshot, and self-exited."
Write-Host $loadedStatus.Value
Write-Host "SCREENSHOT=$image"
Write-Host "LOG=$log"
