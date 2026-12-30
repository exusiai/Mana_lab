[CmdletBinding()]
param(
    [ValidateSet('Preview', 'Scene', 'Build')]
    [string]$Action = 'Scene',
    [string]$Editor = 'G:\subshaft\Unity\6000.7.1f1\Editor\Unity.exe',
    [switch]$RebuildOwnedOutput
)
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..\..')).Path
if (-not (Test-Path -LiteralPath $Editor -PathType Leaf)) { throw "Unity Editor is missing." }
$occupied = @(Get-CimInstance Win32_Process -Filter "name='Unity.exe'" | Where-Object {
    $_.CommandLine -and $_.CommandLine.IndexOf($root, [StringComparison]::OrdinalIgnoreCase) -ge 0
})
if ($occupied.Count -gt 0) { throw "Project already open in Unity. No processes were stopped." }
if ($Action -eq 'Build' -and -not $RebuildOwnedOutput -and
    (Test-Path -LiteralPath (Join-Path $root 'Builds\ManaFrontierExpanded'))) {
    throw "Expanded output already exists; refusing to overwrite files."
}
$runId = [DateTime]::Now.ToString('yyyyMMdd-HHmmss') + '-' + [Guid]::NewGuid().ToString('N').Substring(0,8)
$log = Join-Path $root "Logs\ManaFrontierExpanded\$Action-$runId.log"
if (Test-Path -LiteralPath $log) { throw "Log already exists." }
$protected = @(
    'Builds\ManaFrontier.exe',
    'Builds\ManaFrontier_Data\globalgamemanagers',
    'Builds\ManaFrontier_Data\Managed\Assembly-CSharp.dll',
    'Assets\Scenes\Ruins.unity'
)
$hashes = @{}
foreach ($path in $protected) {
    $hashes[$path] = (Get-FileHash -LiteralPath (Join-Path $root $path) -Algorithm SHA256).Hash
}
$methods = @{
    Preview = @('Preview.Run', 'FRONTIER PLAY MODE PASS:')
    Scene = @('FrontierExpandedBuild.ValidateScene', 'FRONTIER_EXPANDED_SCENE_PASS:')
    Build = @('FrontierExpandedBuild.BuildWindows64', 'FRONTIER_EXPANDED_BUILD_PASS:')
}
$options = @{
    Editor = $Editor
    LogFile = $log
    BuildMethod = $methods[$Action][0]
    SuccessLogPattern = $methods[$Action][1]
}
if ($RebuildOwnedOutput) {
    if ($Action -ne 'Build') { throw "RebuildOwnedOutput only applies to Build." }
    $options.BuildMethod = 'FrontierExpandedBuild.RebuildOwnedWindows64'
}
if ($Action -eq 'Build') { $options.OutputRelativePath = 'Builds\ManaFrontierExpanded\ManaFrontierExpanded.exe' }
else { $options.SkipOutputVerification = $true; $options.NoQuit = $true }
& (Join-Path $root 'Tools\build.ps1') @options
$succeeded = $?
$code = $LASTEXITCODE
foreach ($path in $protected) {
    $current = (Get-FileHash -LiteralPath (Join-Path $root $path) -Algorithm SHA256).Hash
    if ($current -ne $hashes[$path]) { throw "Protected original file changed: $path" }
}
if (-not $succeeded -or $code -ne 0) { throw "Unity $Action failed; see $log" }
Write-Host "[PASS] Protected original files unchanged."
Write-Host "LOG=$log"
