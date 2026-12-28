[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
$script:failures = 0

function Test-Check {
    param(
        [string]$Name,
        [scriptblock]$Condition
    )

    try {
        $result = & $Condition
        if ($result -is [bool] -and $result) {
            Write-Host "[PASS] $Name" -ForegroundColor Green
        } else {
            $detail = if ($result -is [string] -and -not [string]::IsNullOrWhiteSpace($result)) { " - $result" } else { "" }
            Write-Host "[FAIL] $Name$detail" -ForegroundColor Red
            $script:failures++
        }
    } catch {
        Write-Host "[FAIL] $Name - $($_.Exception.Message)" -ForegroundColor Red
        $script:failures++
    }
}

# 1. Scene
Test-Check "Scene exists (Assets/Scenes/Ruins.unity)" {
    $p = Join-Path $projectRoot 'Assets\Scenes\Ruins.unity'
    if (-not (Test-Path -LiteralPath $p -PathType Leaf)) { return "Missing: $p" }
    if ((Get-Item -LiteralPath $p).Length -eq 0) { return "Empty file: $p" }
    return $true
}

# 2. Scripts
foreach ($rel in @('Assets\Scripts\Frontier.cs', 'Assets\Scripts\Encounter.cs', 'Assets\Editor\FrontierBuild.cs')) {
    $relPath = $rel
    Test-Check "Script exists ($($relPath -replace '\\', '/'))" {
        $p = Join-Path $projectRoot $relPath
        if (-not (Test-Path -LiteralPath $p -PathType Leaf)) { return "Missing: $p" }
        if ((Get-Item -LiteralPath $p).Length -eq 0) { return "Empty file: $p" }
        return $true
    }.GetNewClosure()
}

# 3. Packages/manifest.json
Test-Check "Manifest valid (Packages/manifest.json)" {
    $p = Join-Path $projectRoot 'Packages\manifest.json'
    if (-not (Test-Path -LiteralPath $p -PathType Leaf)) { return "Missing: $p" }
    $json = Get-Content -LiteralPath $p -Raw | ConvertFrom-Json
    if ($null -eq $json.dependencies) { return "Missing 'dependencies' key" }
    return $true
}

# 4. ProjectSettings/ProjectVersion.txt
Test-Check "ProjectVersion valid (ProjectSettings/ProjectVersion.txt)" {
    $p = Join-Path $projectRoot 'ProjectSettings\ProjectVersion.txt'
    if (-not (Test-Path -LiteralPath $p -PathType Leaf)) { return "Missing: $p" }
    $content = Get-Content -LiteralPath $p -Raw
    if ($content -notmatch 'm_EditorVersion:\s*\S+') { return "Missing m_EditorVersion entry" }
    return $true
}

# 5. Generated models
Test-Check "Generated models present under Assets" {
    $assetsDir = Join-Path $projectRoot 'Assets'
    if (-not (Test-Path -LiteralPath $assetsDir -PathType Container)) { return "Missing Assets directory" }
    $models = @(Get-ChildItem -LiteralPath $assetsDir -Recurse -File -Include '*.fbx', '*.obj', '*.glb', '*.gltf' -ErrorAction SilentlyContinue)
    if ($models.Count -eq 0) { return "No model files (.fbx/.obj/.glb/.gltf) found under Assets" }
    $empty = @($models | Where-Object { $_.Length -eq 0 })
    if ($empty.Count -gt 0) { return "Empty model file: $($empty[0].FullName)" }
    return $true
}

# 6. Git ignored paths
Test-Check "Git ignored paths (.gitignore)" {
    $gitignore = Join-Path $projectRoot '.gitignore'
    if (-not (Test-Path -LiteralPath $gitignore -PathType Leaf)) { return "Missing .gitignore" }

    $gitCmd = Get-Command git -ErrorAction SilentlyContinue
    if ($null -eq $gitCmd) { return "git CLI not found" }

    $gitDir = Join-Path $projectRoot '.git'
    if (-not (Test-Path -LiteralPath $gitDir)) { return "Not a git repository (.git missing)" }

    $requiredIgnored = @('Library/', 'Temp/', 'Obj/', 'Builds/', 'Logs/', 'UserSettings/')
    $notIgnored = @()
    foreach ($entry in $requiredIgnored) {
        & git -C $projectRoot check-ignore -q -- $entry 2>$null
        if ($LASTEXITCODE -ne 0) {
            $notIgnored += $entry
        }
    }
    if ($notIgnored.Count -gt 0) {
        return "Paths not ignored by git: $($notIgnored -join ', ')"
    }

    $trackedIgnored = @(& git -C $projectRoot ls-files -- 'Library/*' 'Temp/*' 'Obj/*' 'Builds/*' 'Logs/*' 'UserSettings/*' 2>$null)
    if ($trackedIgnored.Count -gt 0) {
        return "Ignored paths are tracked in git: $($trackedIgnored -join ', ')"
    }

    return $true
}

Write-Host ""
if ($script:failures -gt 0) {
    Write-Host "Validation failed with $($script:failures) error(s)." -ForegroundColor Red
    exit 1
}

Write-Host "All validation checks passed." -ForegroundColor Green
exit 0
