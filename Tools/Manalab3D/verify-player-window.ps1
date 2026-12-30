[CmdletBinding()]
param(
    [int]$WindowTimeoutSeconds = 60,
    [int]$GameplayWaitSeconds = 10,
    [string]$LogFile,
    [string]$ScreenshotPath
)

$ErrorActionPreference = 'Stop'
$projectRoot = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..\..')).Path
$player = Join-Path $projectRoot 'Builds\Manalab3D\Manalab3D.exe'

function Stop-Player {
    param([string]$Message, [System.Diagnostics.Process]$Process)
    Write-Host "[ERROR] $Message" -ForegroundColor Red
    if ($null -ne $Process) {
        try {
            $Process.Refresh()
            if (-not $Process.HasExited) {
                if (-not $Process.CloseMainWindow()) {
                    Stop-Process -Id $Process.Id -ErrorAction SilentlyContinue
                } elseif (-not $Process.WaitForExit(10000)) {
                    Stop-Process -Id $Process.Id -ErrorAction SilentlyContinue
                }
            }
        } catch {
            Write-Host "Could not clean up launched player PID $($Process.Id): $($_.Exception.Message)" -ForegroundColor Yellow
        }
    }
    exit 1
}

if (-not (Test-Path -LiteralPath $player -PathType Leaf)) {
    Stop-Player "Built 3D player is missing: $player" $null
}
if (-not (Test-Path -LiteralPath (Join-Path $projectRoot 'Builds\Manalab3D\Manalab3D_Data') -PathType Container)) {
    Stop-Player "Built 3D player data directory is missing." $null
}

$existing = @(Get-CimInstance Win32_Process -Filter "name='Manalab3D.exe'" -ErrorAction Stop |
    Where-Object { $_.ExecutablePath -and $_.ExecutablePath.Equals($player, [StringComparison]::OrdinalIgnoreCase) })
if ($existing.Count -gt 0) {
    $ids = ($existing | ForEach-Object { $_.ProcessId }) -join ', '
    Stop-Player "A Manalab3D player is already running with PID(s) $ids; no existing process was touched." $null
}

if ([string]::IsNullOrWhiteSpace($LogFile)) {
    $LogFile = Join-Path $projectRoot 'Logs\Manalab3D\player-smoke.log'
}
if ([string]::IsNullOrWhiteSpace($ScreenshotPath)) {
    $ScreenshotPath = Join-Path $projectRoot 'Builds\Manalab3D\player-window.png'
}
$logParent = Split-Path -Parent $LogFile
if (-not [string]::IsNullOrWhiteSpace($logParent) -and -not (Test-Path -LiteralPath $logParent -PathType Container)) {
    New-Item -ItemType Directory -Path $logParent -Force | Out-Null
}
$screenshotParent = Split-Path -Parent $ScreenshotPath
if (-not [string]::IsNullOrWhiteSpace($screenshotParent) -and -not (Test-Path -LiteralPath $screenshotParent -PathType Container)) {
    New-Item -ItemType Directory -Path $screenshotParent -Force | Out-Null
}

$captureAvailable = $false
try {
    Add-Type -AssemblyName System.Drawing -ErrorAction Stop
    Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class Manalab3DWindowCapture
{
    [StructLayout(LayoutKind.Sequential)]
    public struct RECT { public int Left; public int Top; public int Right; public int Bottom; }
    [DllImport("user32.dll")]
    public static extern bool GetWindowRect(IntPtr hWnd, out RECT rect);
    [DllImport("user32.dll")]
    public static extern bool SetForegroundWindow(IntPtr hWnd);
}
'@ -ErrorAction Stop
    $captureAvailable = $true
} catch {
    Write-Host "[WARN] Window screenshot capture is unavailable: $($_.Exception.Message)" -ForegroundColor Yellow
}

$argumentList = '-logFile "{0}"' -f $LogFile
$process = $null
try {
    $process = Start-Process -FilePath $player -ArgumentList $argumentList -PassThru
} catch {
    Stop-Player "Could not start the built 3D player: $($_.Exception.Message)" $null
}

$deadline = [DateTime]::UtcNow.AddSeconds($WindowTimeoutSeconds)
$gameplayReadyAt = $null
while ([DateTime]::UtcNow -lt $deadline) {
    Start-Sleep -Milliseconds 500
    $process.Refresh()
    if ($process.HasExited) {
        Stop-Player "Player exited before presenting a window (exit code $($process.ExitCode)). See $LogFile" $process
    }
    if ($process.MainWindowHandle -ne [IntPtr]::Zero) {
        if ($null -eq $gameplayReadyAt) {
            $gameplayReadyAt = [DateTime]::UtcNow.AddSeconds([Math]::Max(0, $GameplayWaitSeconds))
        }
        if ([DateTime]::UtcNow -lt $gameplayReadyAt) {
            continue
        }

        $windowTitle = $process.MainWindowTitle
        if ($captureAvailable) {
            $bitmap = $null
            $graphics = $null
            try {
                [void][Manalab3DWindowCapture]::SetForegroundWindow($process.MainWindowHandle)
                Start-Sleep -Milliseconds 500
                $windowRect = New-Object -TypeName 'Manalab3DWindowCapture+RECT'
                if (-not [Manalab3DWindowCapture]::GetWindowRect($process.MainWindowHandle, [ref]$windowRect)) {
                    throw "GetWindowRect failed for PID $($process.Id)."
                }
                $width = $windowRect.Right - $windowRect.Left
                $height = $windowRect.Bottom - $windowRect.Top
                if ($width -le 0 -or $height -le 0) {
                    throw "The player window has invalid bounds ($width x $height)."
                }
                $bitmap = [System.Drawing.Bitmap]::new($width, $height)
                $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
                $graphics.CopyFromScreen($windowRect.Left, $windowRect.Top, 0, 0, $bitmap.Size)
                $bitmap.Save($ScreenshotPath, [System.Drawing.Imaging.ImageFormat]::Png)
                Write-Host "[PASS] Captured actual Player window: $ScreenshotPath" -ForegroundColor Green
            } catch {
                Write-Host "[WARN] Could not capture the Player window: $($_.Exception.Message)" -ForegroundColor Yellow
            } finally {
                if ($null -ne $graphics) { $graphics.Dispose() }
                if ($null -ne $bitmap) { $bitmap.Dispose() }
            }
        }

        $closed = $process.CloseMainWindow()
        if (-not $closed) {
            Stop-Player "Player opened but its window could not be closed gracefully (PID $($process.Id))." $process
        }
        if (-not $process.WaitForExit(15000)) {
            Stop-Player "Player window was visible but did not close in time (PID $($process.Id))." $process
        }

        Write-Host "[PASS] 3D player window opened: '$windowTitle' (PID $($process.Id)); test process closed cleanly."
        if (Test-Path -LiteralPath $ScreenshotPath -PathType Leaf) {
            Write-Host "       Player screenshot: $ScreenshotPath"
        }
        exit 0
    }
}

Stop-Player "Player did not present a window within $WindowTimeoutSeconds seconds. See $LogFile" $process
