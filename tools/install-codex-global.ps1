param(
    [switch]$DryRun,
    [switch]$Preview,
    [switch]$Yes,
    [switch]$Force,
    [switch]$WithDelivery,
    [switch]$Help,
    [string]$CodexHome = "",
    [string]$RulesDir = ""
)

$ErrorActionPreference = "Stop"

function Write-Usage {
    @"
Usage:
  powershell -ExecutionPolicy Bypass -File tools\install-codex-global.ps1 [-DryRun] [-Yes] [-Force] [-WithDelivery] [-CodexHome PATH] [-RulesDir PATH]

Installs a small Codex global TIC loader and tic-* skill wrappers.
It does not copy TIC project Skills into global skills.
Use -WithDelivery to register the TIC delivery hooks with Node.js 20+ and delivery-checks dependencies.
"@
}

if ($Help) {
    Write-Usage
    exit 0
}

if ($Preview) {
    $DryRun = $true
}

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$PackageRoot = (Resolve-Path (Join-Path $ScriptDir "..")).Path
if ([string]::IsNullOrWhiteSpace($CodexHome)) {
    if ($env:CODEX_HOME) {
        $CodexHome = $env:CODEX_HOME
    } else {
        $CodexHome = Join-Path $HOME ".codex"
    }
}
if ([string]::IsNullOrWhiteSpace($RulesDir)) {
    $RulesDir = $PackageRoot
}

if (Test-Path -LiteralPath $CodexHome -PathType Container) {
    $CodexHome = (Resolve-Path -LiteralPath $CodexHome).Path
} else {
    $CodexHome = [System.IO.Path]::GetFullPath($CodexHome)
}
$RulesDir = (Resolve-Path -LiteralPath $RulesDir).Path
$VersionPath = Join-Path $PackageRoot "VERSION"
$Version = if (Test-Path -LiteralPath $VersionPath) { (Get-Content -LiteralPath $VersionPath -Raw -Encoding UTF8).Trim() } else { "unknown" }
$ResolveStep = (Get-Content -LiteralPath (Join-Path $PackageRoot "templates/codex-global/resolve.md") -Raw -Encoding UTF8).TrimEnd()
$BeginMarker = "<!-- TIC_CODEX_GLOBAL_BEGIN -->"
$EndMarker = "<!-- TIC_CODEX_GLOBAL_END -->"
$Stamp = Get-Date -Format "yyyyMMddHHmmss"
$Planned = New-Object System.Collections.Generic.List[string]
$LegacySkillManifest = if ($env:TIC_LEGACY_SKILL_MANIFEST) {
    $env:TIC_LEGACY_SKILL_MANIFEST
} else {
    Join-Path $PackageRoot "tools/legacy-tic-skill-bundles.sha256"
}

function Add-Plan {
    param([string]$Item)
    [void]$Planned.Add($Item)
}

function Render-Template {
    param([string]$Source)
    $content = Get-Content -LiteralPath $Source -Raw -Encoding UTF8
    $content = $content.Replace("{{TIC_RESOLVE}}", $ResolveStep)
    $content = $content.Replace("{{TIC_RULES_DIR}}", $RulesDir)
    $content = $content.Replace("{{TIC_VERSION}}", $Version)
    return $content
}

function Backup-File {
    param([string]$Target)
    $relative = $Target.Substring($CodexHome.Length).TrimStart([char[]]@('\', '/'))
    $backup = Join-Path (Join-Path $CodexHome ".tic-backups") (Join-Path (Join-Path "codex-global" $Stamp) $relative)
    $backupDir = Split-Path -Parent $backup
    New-Item -ItemType Directory -Force -Path $backupDir | Out-Null
    Copy-Item -LiteralPath $Target -Destination $backup -Force
}

function Backup-Path {
    param([string]$Target)
    $relative = $Target.Substring($CodexHome.Length).TrimStart([char[]]@('\', '/'))
    $backup = Join-Path (Join-Path $CodexHome ".tic-backups") (Join-Path (Join-Path "codex-global" $Stamp) $relative)
    $backupDir = Split-Path -Parent $backup
    New-Item -ItemType Directory -Force -Path $backupDir | Out-Null
    Copy-Item -LiteralPath $Target -Destination $backup -Recurse -Force
}

function Get-NormalizedFileSha256 {
    param([string]$Target)

    $bytes = [System.IO.File]::ReadAllBytes($Target)
    $normalized = New-Object byte[] $bytes.Length
    $length = 0
    for ($index = 0; $index -lt $bytes.Length; $index++) {
        if ($bytes[$index] -eq 13 -and
            (($index + 1 -lt $bytes.Length -and $bytes[$index + 1] -eq 10) -or
             $index + 1 -eq $bytes.Length)) {
            continue
        }
        $normalized[$length] = $bytes[$index]
        $length++
    }

    $sha256 = [System.Security.Cryptography.SHA256]::Create()
    try {
        $hashBytes = $sha256.ComputeHash($normalized, 0, $length)
        return ([System.BitConverter]::ToString($hashBytes)).Replace("-", "").ToLowerInvariant()
    } finally {
        $sha256.Dispose()
    }
}

function Test-LegacySkillBundle {
    param(
        [string]$SkillName,
        [string]$SkillDir
    )

    if (-not (Test-Path -LiteralPath $LegacySkillManifest -PathType Leaf)) {
        return $false
    }

    $entries = @(
        foreach ($line in Get-Content -LiteralPath $LegacySkillManifest -Encoding UTF8) {
            if ([string]::IsNullOrWhiteSpace($line) -or $line.StartsWith("#")) {
                continue
            }
            $parts = $line.Split('|')
            if ($parts.Count -eq 4 -and $parts[0] -eq $SkillName) {
                [pscustomobject]@{
                    Bundle = $parts[1]
                    Hash = $parts[2].ToLowerInvariant()
                    RelativePath = $parts[3]
                }
            }
        }
    )
    if ($entries.Count -eq 0) {
        return $false
    }

    $actualFiles = @([System.IO.Directory]::GetFiles($SkillDir, "*", [System.IO.SearchOption]::AllDirectories))
    $rootPrefix = [System.IO.Path]::GetFullPath($SkillDir).TrimEnd([char[]]@('\', '/')) + [System.IO.Path]::DirectorySeparatorChar
    foreach ($bundleId in @($entries.Bundle | Sort-Object -Unique)) {
        $bundleEntries = @($entries | Where-Object { $_.Bundle -eq $bundleId })
        if ($actualFiles.Count -ne $bundleEntries.Count) {
            continue
        }

        $matched = $true
        foreach ($entry in $bundleEntries) {
            $asset = [System.IO.Path]::GetFullPath((Join-Path $SkillDir $entry.RelativePath))
            if (-not $asset.StartsWith($rootPrefix, [System.StringComparison]::OrdinalIgnoreCase) -or
                -not (Test-Path -LiteralPath $asset -PathType Leaf)) {
                $matched = $false
                break
            }
            $actualHash = Get-NormalizedFileSha256 -Target $asset
            if ($actualHash -ne $entry.Hash) {
                $matched = $false
                break
            }
        }
        if ($matched) {
            return $true
        }
    }

    return $false
}

function Remove-LegacyGlobalTicSkill {
    param([string]$SkillName)

    $skillDir = Join-Path (Join-Path $CodexHome "skills") $SkillName
    $skillFile = Join-Path $skillDir "SKILL.md"
    if (-not (Test-Path -LiteralPath $skillFile -PathType Leaf)) {
        return
    }

    $content = Get-Content -LiteralPath $skillFile -Raw -Encoding UTF8
    if (-not $content.Contains("name: $SkillName")) {
        return
    }

    if (-not (Test-LegacySkillBundle -SkillName $SkillName -SkillDir $skillDir)) {
        Add-Plan "preserve unrecognized or customized global skill bundle skills/$SkillName"
        return
    }

    Add-Plan "remove backed-up legacy global TIC skill bundle skills/$SkillName"
    if (-not $DryRun) {
        Backup-Path $skillDir
        Remove-Item -LiteralPath $skillDir -Recurse -Force
    }
}

function Remove-LegacyGlobalTicSkills {
    Remove-LegacyGlobalTicSkill -SkillName "git-flow-operator"
    Remove-LegacyGlobalTicSkill -SkillName "release-ops-handoff"
    Remove-LegacyGlobalTicSkill -SkillName "release-train-handoff"
}

function Merge-GlobalAgents {
    $template = Join-Path $PackageRoot "templates/codex-global/AGENTS.md"
    $target = Join-Path $CodexHome "AGENTS.md"
    $rendered = (Render-Template $template).TrimEnd("`r", "`n")
    $block = "$BeginMarker`r`n$rendered`r`n$EndMarker`r`n"

    if (-not (Test-Path -LiteralPath $target)) {
        Add-Plan "create AGENTS.md global TIC loader"
        if (-not $DryRun) {
            Set-Content -LiteralPath $target -Value $block -Encoding UTF8 -NoNewline
        }
        return
    }

    $existing = Get-Content -LiteralPath $target -Raw -Encoding UTF8
    if ($existing.Contains($BeginMarker) -and $existing.Contains($EndMarker)) {
        Add-Plan "replace existing TIC loader block in AGENTS.md"
        if (-not $DryRun) {
            Backup-File $target
            $pattern = [regex]::Escape($BeginMarker) + ".*?" + [regex]::Escape($EndMarker)
            $updated = [regex]::Replace($existing, $pattern, $block.TrimEnd().Replace('$', '$$'), [System.Text.RegularExpressions.RegexOptions]::Singleline)
            Set-Content -LiteralPath $target -Value $updated -Encoding UTF8 -NoNewline
        }
    } else {
        Add-Plan "append TIC loader block to existing AGENTS.md"
        if (-not $DryRun) {
            Backup-File $target
            $updated = $existing + "`r`n`r`n" + $block
            Set-Content -LiteralPath $target -Value $updated -Encoding UTF8 -NoNewline
        }
    }
}

function Install-SkillWrappers {
    $sourceRoot = Join-Path $PackageRoot "templates/codex-global/skills"
    foreach ($dir in Get-ChildItem -LiteralPath $sourceRoot -Directory) {
        $source = Join-Path $dir.FullName "SKILL.md"
        $destination = Join-Path (Join-Path $CodexHome "skills") (Join-Path $dir.Name "SKILL.md")

        if ((Test-Path -LiteralPath $destination) -and -not $Force) {
            $existing = Get-Content -LiteralPath $destination -Raw -Encoding UTF8
            if (-not $existing.Contains("Codex global wrapper for Team-Intelligence-Center")) {
                Add-Plan "skip existing non-TIC skill wrapper: skills/$($dir.Name)/SKILL.md"
                continue
            }
        }

        if (Test-Path -LiteralPath $destination) {
            Add-Plan "replace skills/$($dir.Name)/SKILL.md with backup"
        } else {
            Add-Plan "create skills/$($dir.Name)/SKILL.md"
        }

        if (-not $DryRun) {
            New-Item -ItemType Directory -Force -Path (Split-Path -Parent $destination) | Out-Null
            if (Test-Path -LiteralPath $destination) {
                Backup-File $destination
            }
            Set-Content -LiteralPath $destination -Value (Render-Template $source) -Encoding UTF8
        }
    }
}

if ($WithDelivery) {
    if (-not (Get-Command node -ErrorAction SilentlyContinue)) {
        throw "Install Node.js 20 or later to use -WithDelivery."
    }
    $deliveryInstaller = Join-Path $RulesDir "tools/delivery-checks/install-codex.mjs"
    node $deliveryInstaller --codex-home $CodexHome --dry-run
    if ($LASTEXITCODE -ne 0) { throw "TIC delivery hook preflight failed." }
}

if (-not $DryRun -and -not $Yes) {
    $answer = Read-Host "Install TIC Codex global loader into $CodexHome? [y/N]"
    if ($answer -notin @("y", "Y", "yes", "YES")) {
        Write-Host "Cancelled before writing."
        exit 1
    }
}

if (-not $DryRun) {
    New-Item -ItemType Directory -Force -Path $CodexHome | Out-Null
    $CodexHome = (Resolve-Path -LiteralPath $CodexHome).Path
}

Remove-LegacyGlobalTicSkills
Merge-GlobalAgents
Install-SkillWrappers
if ($WithDelivery -and -not $DryRun) {
    node $deliveryInstaller --codex-home $CodexHome
    if ($LASTEXITCODE -ne 0) { throw "TIC delivery hook registration failed." }
}

Write-Host "Team-Intelligence-Center Codex global install plan for ${CodexHome}:"
foreach ($item in $Planned) {
    Write-Host "  - $item"
}

if ($DryRun) {
    Write-Host ""
    Write-Host "Dry run only. No files changed."
} else {
    Write-Host ""
    Write-Host "Codex global loader install complete."
}
