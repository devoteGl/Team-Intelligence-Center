param(
    [switch]$DryRun,
    [switch]$Yes,
    [switch]$Force,
    [switch]$RegenerateAdapter,
    [switch]$Help,
    [string]$RulesDir = "",
    [string]$ProjectRoot = (Get-Location).Path
)

$ErrorActionPreference = "Stop"

function Write-Usage {
    @"
Usage:
  powershell -ExecutionPolicy Bypass -File tools/bootstrap-project.ps1 [-DryRun] [-Yes] [-Force] [-RegenerateAdapter] [-RulesDir PATH] [-ProjectRoot PATH]

Options:
  -DryRun        Show planned writes without changing files.
  -Yes          Skip interactive confirmation.
  -Force        Refresh recognized generated files; preserve customized files and the project adapter.
  -RegenerateAdapter
                Replace an existing project adapter with a newly detected profile after backup.
  -RulesDir     Path to Team-Intelligence-Center. Project-local paths are recorded as relative; external paths are written only to .tic-rules.local.
  -ProjectRoot  Target project root. Defaults to the current directory.
"@
}

if ($PSBoundParameters.ContainsKey("Help")) {
    Write-Usage
    exit 0
}

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$PackageRoot = (Resolve-Path (Join-Path $ScriptDir "..")).Path

if (-not (Test-Path -LiteralPath $ProjectRoot -PathType Container)) {
    throw "Project root does not exist: $ProjectRoot"
}

$ProjectRoot = (Resolve-Path -LiteralPath $ProjectRoot).Path
if ([string]::IsNullOrWhiteSpace($RulesDir)) {
    $RulesDir = $PackageRoot
}
$RulesDir = (Resolve-Path -LiteralPath $RulesDir).Path

$VersionPath = Join-Path $PackageRoot "VERSION"
if (Test-Path -LiteralPath $VersionPath) {
    $Version = (Get-Content -LiteralPath $VersionPath -Raw -Encoding UTF8).Trim()
} else {
    $Version = "unknown"
}

$PackageId = "Team_Intelligence_Center_$Version"
$BeginMarker = "<!-- TIC_LIGHT_AUTOMATION_BEGIN -->"
$EndMarker = "<!-- TIC_LIGHT_AUTOMATION_END -->"
$Stamp = Get-Date -Format "yyyyMMddHHmmss"
$Planned = New-Object System.Collections.Generic.List[string]
$LegacySkillManifest = if ($env:TIC_LEGACY_SKILL_MANIFEST) {
    $env:TIC_LEGACY_SKILL_MANIFEST
} else {
    Join-Path $PackageRoot "tools/legacy-tic-skill-bundles.sha256"
}

function Get-ProjectRelativeRulesPath {
    $root = [System.IO.Path]::GetFullPath($ProjectRoot).TrimEnd([char[]]@('\', '/'))
    $path = [System.IO.Path]::GetFullPath($RulesDir).TrimEnd([char[]]@('\', '/'))
    if ($path -eq $root) {
        return "."
    }

    $rootWithSeparator = $root + [System.IO.Path]::DirectorySeparatorChar
    if ($path.StartsWith($rootWithSeparator, [System.StringComparison]::OrdinalIgnoreCase)) {
        $relative = $path.Substring($rootWithSeparator.Length)
        return $relative.Replace("\", "/")
    }

    return ""
}

$RulesProjectPath = Get-ProjectRelativeRulesPath
$RulesSourceMode = if ([string]::IsNullOrWhiteSpace($RulesProjectPath)) { "local_config" } else { "project_relative" }

if (-not $DryRun -and -not $Yes) {
    $answer = Read-Host "Install Team-Intelligence-Center lightweight rules into $ProjectRoot? [y/N]"
    if ($answer -notin @("y", "Y", "yes", "YES")) {
        Write-Host "Cancelled before writing."
        exit 1
    }
}

function Add-Plan {
    param([string]$Item)
    [void]$Planned.Add($Item)
}

function Render-Template {
    param([string]$Source)
    $content = Get-Content -LiteralPath $Source -Raw -Encoding UTF8
    $content = $content.Replace("{{TIC_RULES_DIR}}", $RulesDir)
    $content = $content.Replace("{{TIC_VERSION}}", $Version)
    return $content
}

function Backup-File {
    param([string]$Target)
    $relative = $Target.Substring($ProjectRoot.Length).TrimStart([char[]]@('\', '/'))
    $backup = Join-Path (Join-Path $ProjectRoot ".tic-backups") (Join-Path $Stamp $relative)
    $backupDir = Split-Path -Parent $backup
    New-Item -ItemType Directory -Force -Path $backupDir | Out-Null
    Copy-Item -LiteralPath $Target -Destination $backup -Force
}

function Backup-Path {
    param([string]$Target)
    $relative = $Target.Substring($ProjectRoot.Length).TrimStart([char[]]@('\', '/'))
    $backup = Join-Path (Join-Path $ProjectRoot ".tic-backups") (Join-Path $Stamp $relative)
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

function Remove-LegacyTicCodexSkill {
    param([string]$SkillName)

    $skillDir = Join-Path (Join-Path (Join-Path $ProjectRoot ".codex") "skills") $SkillName
    $skillFile = Join-Path $skillDir "SKILL.md"
    if (-not (Test-Path -LiteralPath $skillFile -PathType Leaf)) {
        return
    }

    $content = Get-Content -LiteralPath $skillFile -Raw -Encoding UTF8
    if (-not $content.Contains("name: $SkillName")) {
        return
    }

    if (-not (Test-LegacySkillBundle -SkillName $SkillName -SkillDir $skillDir)) {
        Add-Plan "preserve unrecognized or customized skill bundle .codex/skills/$SkillName"
        return
    }

    Add-Plan "remove backed-up legacy TIC skill bundle .codex/skills/$SkillName"
    if (-not $DryRun) {
        Backup-Path $skillDir
        Remove-Item -LiteralPath $skillDir -Recurse -Force
    }
}

function Remove-LegacyTicCodexSkills {
    Remove-LegacyTicCodexSkill -SkillName "release-train-handoff"
    Remove-LegacyTicCodexSkill -SkillName "git-flow-operator"
}

function Get-ManagedTextHash {
    param([string]$Content)
    $normalized = $Content.Replace("`r`n", "`n").TrimStart([char]0xFEFF).Replace($RulesDir, '{{TIC_RULES_DIR}}')
    $normalized = [regex]::Replace($normalized, '(?m)^((?:Rules source:|规则来源：)[ \t]*`)[^`\r\n]*`', '$1{{TIC_RULES_DIR}}`')
    $normalized = [regex]::Replace($normalized, '(?m)^((?:Rules version:|规则版本：)[ \t]*`)[0-9]+\.[0-9]+\.[0-9]+`', '$1{{TIC_VERSION}}`').Trim()
    $sha = [System.Security.Cryptography.SHA256]::Create()
    try {
        return (($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($normalized)) | ForEach-Object { $_.ToString('x2') }) -join '')
    } finally { $sha.Dispose() }
}

function Test-ManagedTemplate {
    param([string]$Content, [string]$Template)
    $actual = Get-ManagedTextHash -Content $Content
    $current = Get-ManagedTextHash -Content (Get-Content -LiteralPath (Join-Path $PackageRoot $Template) -Raw -Encoding UTF8)
    if ($actual -eq $current) { return $true }
    return @(Get-Content -LiteralPath (Join-Path $ScriptDir 'managed-template-history.sha256') -Encoding UTF8) -contains "$Template|$actual"
}

function Get-EngineeringSources {
    $lines = @((Render-Template (Join-Path $PackageRoot 'templates/ai-harness/engineering-baseline.md')))
    $lines += "`n已发现的规范候选（读取后核实适用范围）："
    foreach ($name in @('AGENTS.md', 'CLAUDE.md', 'GEMINI.md', 'CODING_STANDARDS.md', 'CONTRIBUTING.md', 'docs/CODING_STANDARDS.md')) {
        if (Test-Path -LiteralPath (Join-Path $ProjectRoot $name) -PathType Leaf) {
            $lines += "- [$name](../$name)"
        }
    }
    return ($lines -join "`n")
}

function Merge-Agents {
    $template = Join-Path $PackageRoot "templates/AGENTS.md"
    $target = Join-Path $ProjectRoot "AGENTS.md"
    if ((Get-Item -LiteralPath $target -Force -ErrorAction SilentlyContinue).LinkType) {
        Add-Plan "preserve linked AGENTS.md"
        return
    }
    $rendered = (Render-Template $template).TrimEnd("`r", "`n")
    $block = "$BeginMarker`r`n$rendered`r`n$EndMarker`r`n"

    if (-not (Test-Path -LiteralPath $target)) {
        Add-Plan "create AGENTS.md"
        if (-not $DryRun) {
            Set-Content -LiteralPath $target -Value $block -Encoding UTF8 -NoNewline
        }
        return
    }

    $existing = [string](Get-Content -LiteralPath $target -Raw -Encoding UTF8)
    if ($existing.Contains($BeginMarker) -or $existing.Contains($EndMarker)) {
        if ([regex]::Matches($existing, [regex]::Escape($BeginMarker)).Count -ne 1 -or
            [regex]::Matches($existing, [regex]::Escape($EndMarker)).Count -ne 1 -or
            $existing.IndexOf($BeginMarker) -gt $existing.IndexOf($EndMarker)) {
            Add-Plan "preserve malformed or duplicate TIC markers in AGENTS.md"
            return
        }
        $blockMatch = [regex]::Match($existing, [regex]::Escape($BeginMarker) + '(.*?)' + [regex]::Escape($EndMarker), [System.Text.RegularExpressions.RegexOptions]::Singleline)
        if (-not (Test-ManagedTemplate -Content $blockMatch.Groups[1].Value -Template 'templates/AGENTS.md')) {
            Add-Plan "preserve customized TIC block in AGENTS.md; review project restrictions before migration"
            return
        }
        Add-Plan "replace TIC block in AGENTS.md"
        if (-not $DryRun) {
            Backup-File $target
            $pattern = [regex]::Escape($BeginMarker) + ".*?" + [regex]::Escape($EndMarker)
            $updated = [regex]::Replace($existing, $pattern, $block.TrimEnd().Replace('$', '$$'), [System.Text.RegularExpressions.RegexOptions]::Singleline)
            $extraBlankLines = '(' + [regex]::Escape($EndMarker) + '\r?\n)(?:[ \t]*\r?\n)+\z'
            $updated = [regex]::Replace($updated, $extraBlankLines, '$1')
            Set-Content -LiteralPath $target -Value $updated -Encoding UTF8 -NoNewline
        }
    } else {
        Add-Plan "append TIC block to AGENTS.md"
        if (-not $DryRun) {
            Backup-File $target
            $updated = $existing + "`r`n`r`n" + $block
            Set-Content -LiteralPath $target -Value $updated -Encoding UTF8 -NoNewline
        }
    }
}

function Install-TemplateFile {
    param(
        [string]$Source,
        [string]$Destination
    )

    $relative = $Destination.Substring($ProjectRoot.Length).TrimStart([char[]]@('\', '/'))
    if ((Get-Item -LiteralPath $Destination -Force -ErrorAction SilentlyContinue).LinkType) {
        Add-Plan "preserve linked template $relative"
        return
    }
    if ((Test-Path -LiteralPath $Destination) -and -not $Force) {
        Add-Plan "skip existing $relative"
        return
    }

    if (Test-Path -LiteralPath $Destination) {
        $template = $Source.Substring($PackageRoot.Length).TrimStart([char[]]@('\', '/')).Replace('\', '/')
        if (-not (Test-ManagedTemplate -Content (Get-Content -LiteralPath $Destination -Raw -Encoding UTF8) -Template $template)) {
            Add-Plan "preserve customized template $relative"
            return
        }
    }
    if (Test-Path -LiteralPath $Destination) {
        Add-Plan "overwrite $relative with backup"
    } else {
        Add-Plan "create $relative"
    }

    if (-not $DryRun) {
        $destDir = Split-Path -Parent $Destination
        New-Item -ItemType Directory -Force -Path $destDir | Out-Null
        if (Test-Path -LiteralPath $Destination) {
            Backup-File $Destination
        }
        Set-Content -LiteralPath $Destination -Value (Render-Template $Source) -Encoding UTF8
    }
}

function Install-PreservedTemplateFile {
    param(
        [string]$Source,
        [string]$Destination
    )

    $relative = $Destination.Substring($ProjectRoot.Length).TrimStart([char[]]@('\', '/'))
    if (Test-Path -LiteralPath $Destination) {
        Add-Plan "preserve existing $relative"
        return
    }

    Add-Plan "create $relative"
    if (-not $DryRun) {
        $destDir = Split-Path -Parent $Destination
        New-Item -ItemType Directory -Force -Path $destDir | Out-Null
        Set-Content -LiteralPath $Destination -Value (Render-Template $Source) -Encoding UTF8
    }
}

function Get-PackageManager {
    if (Test-Path -LiteralPath (Join-Path $ProjectRoot "pnpm-lock.yaml")) { return "pnpm" }
    if (Test-Path -LiteralPath (Join-Path $ProjectRoot "yarn.lock")) { return "yarn" }
    if (Test-Path -LiteralPath (Join-Path $ProjectRoot "package-lock.json")) { return "npm" }
    if ((Test-Path -LiteralPath (Join-Path $ProjectRoot "bun.lockb")) -or (Test-Path -LiteralPath (Join-Path $ProjectRoot "bun.lock"))) { return "bun" }
    if (Test-Path -LiteralPath (Join-Path $ProjectRoot "package.json")) { return "npm 或项目约定" }
    return "未检测到 Node 包管理器"
}

function Get-DetectedStackFiles {
    $files = @(
        "package.json",
        "pnpm-workspace.yaml",
        "turbo.json",
        "vite.config.ts",
        "vite.config.js",
        "next.config.js",
        "nuxt.config.ts",
        "tsconfig.json",
        "pyproject.toml",
        "requirements.txt",
        "go.mod",
        "pom.xml",
        "build.gradle",
        "Cargo.toml",
        "Dockerfile",
        "docker-compose.yml"
    )
    $found = @()
    foreach ($file in $files) {
        if (Test-Path -LiteralPath (Join-Path $ProjectRoot $file)) {
            $found += "``$file``"
        }
    }
    if ($found.Count -eq 0) { return "未检测到常见技术栈文件" }
    return ($found -join "、")
}

function Get-SubmodulePaths {
    $gitmodules = Join-Path $ProjectRoot ".gitmodules"
    if (-not (Test-Path -LiteralPath $gitmodules)) {
        return @()
    }

    $paths = @()
    foreach ($line in Get-Content -LiteralPath $gitmodules -Encoding UTF8) {
        if ($line -match '^\s*path\s*=\s*(.+?)\s*$') {
            $paths += $Matches[1]
        }
    }
    return $paths
}

function Get-DetectedCommonDirs {
    $dirs = @("src", "app", "apps", "packages", "components", "pages", "router", "routes", "api", "server", "backend", "frontend", "web", "admin", "miniapp", "tests", "test", "docs", "config", "scripts")
    $found = @()
    foreach ($dir in $dirs) {
        if (Test-Path -LiteralPath (Join-Path $ProjectRoot $dir) -PathType Container) {
            $found += "``$dir/``"
        }
    }
    foreach ($submodule in @(Get-SubmodulePaths)) {
        if ((Test-Path -LiteralPath (Join-Path $ProjectRoot $submodule) -PathType Container) -and
            ($found -notcontains "``$submodule/``")) {
            $found += "``$submodule/``"
        }
    }
    if ($found.Count -eq 0) { return "未检测到常见模块目录" }
    return ($found -join "、")
}

function Get-WorkspaceOwnerType {
    if ((Test-Path -LiteralPath (Join-Path $ProjectRoot ".gitmodules")) -or
        (Test-Path -LiteralPath (Join-Path $ProjectRoot "pnpm-workspace.yaml")) -or
        (Test-Path -LiteralPath (Join-Path $ProjectRoot "apps") -PathType Container) -or
        (Test-Path -LiteralPath (Join-Path $ProjectRoot "packages") -PathType Container)) {
        return "workspace"
    }
    return "project"
}

function Get-ChildProjectsYaml {
    $paths = @(Get-SubmodulePaths)
    if ($paths.Count -eq 0) {
        return " []"
    }

    $lines = @()
    foreach ($path in $paths) {
        $escaped = $path.Replace("\", "\\").Replace('"', '\"')
        $lines += "    - `"$escaped`""
    }
    return "`r`n" + ($lines -join "`r`n")
}

function Get-MonorepoSummary {
    $parts = @()
    $submodules = @(Get-SubmodulePaths)
    if ($submodules.Count -gt 0) {
        $formatted = @($submodules | ForEach-Object { "``$_/``" }) -join "、"
        $parts += "检测到 ``.gitmodules``，子项目 $formatted"
    }
    if (Test-Path -LiteralPath (Join-Path $ProjectRoot "pnpm-workspace.yaml")) { $parts += "检测到 ``pnpm-workspace.yaml``" }
    if (Test-Path -LiteralPath (Join-Path $ProjectRoot "apps") -PathType Container) { $parts += "检测到 ``apps/``" }
    if (Test-Path -LiteralPath (Join-Path $ProjectRoot "packages") -PathType Container) { $parts += "检测到 ``packages/``" }
    if ($parts.Count -eq 0) {
        return "未检测到常见 monorepo 或多仓工作区结构"
    }
    return ($parts -join "；")
}

function Get-NodeVersionSummary {
    $parts = @()
    $nvmrc = Join-Path $ProjectRoot ".nvmrc"
    $nodeVersionFile = Join-Path $ProjectRoot ".node-version"
    $packageJson = Join-Path $ProjectRoot "package.json"

    if (Test-Path -LiteralPath $nvmrc) {
        $parts += ".nvmrc=$((Get-Content -LiteralPath $nvmrc -Raw -Encoding UTF8).Trim())"
    }
    if (Test-Path -LiteralPath $nodeVersionFile) {
        $parts += ".node-version=$((Get-Content -LiteralPath $nodeVersionFile -Raw -Encoding UTF8).Trim())"
    }
    if (Test-Path -LiteralPath $packageJson) {
        try {
            $pkg = Get-Content -LiteralPath $packageJson -Raw -Encoding UTF8 | ConvertFrom-Json
            if ($pkg.engines -and $pkg.engines.node) {
                $parts += "package.json engines.node=$($pkg.engines.node)"
            }
        } catch {
            $parts += "package.json 解析失败"
        }
    }

    if ($parts.Count -eq 0) {
        return "未声明；请在项目中补充 .nvmrc、.node-version 或 package.json engines.node"
    }
    return ($parts -join "；")
}

function Format-DependencyNames {
    param($Object)
    if (-not $Object) { return "无" }
    $names = @($Object.PSObject.Properties.Name | Sort-Object)
    if ($names.Count -eq 0) { return "无" }
    $limit = 40
    $shown = @($names | Select-Object -First $limit | ForEach-Object { "``$_``" }) -join "、"
    if ($names.Count -gt $limit) {
        return "$shown 等 $($names.Count) 项"
    }
    return $shown
}

function Get-PackageJsonSection {
    $packageJson = Join-Path $ProjectRoot "package.json"
    if (-not (Test-Path -LiteralPath $packageJson)) {
        return '未检测到 `package.json`。如果本项目不是 Node 项目，请在“常用命令”和“模块地图”中补充真实技术栈信息。'
    }

    try {
        $pkg = Get-Content -LiteralPath $packageJson -Raw -Encoding UTF8 | ConvertFrom-Json
    } catch {
        return "检测到 ``package.json``，但 JSON 解析失败。请研发手工补充 scripts、dependencies 和工作区关系。"
    }

    $name = if ($pkg.name) { "``$($pkg.name)``" } else { "未声明" }
    $versionText = if ($pkg.version) { "``$($pkg.version)``" } else { "未声明" }
    $type = if ($pkg.type) { "``$($pkg.type)``" } else { "未声明" }
    $packageManagerField = if ($pkg.packageManager) { "``$($pkg.packageManager)``" } else { "未声明" }
    $workspaces = "未声明"
    if ($pkg.workspaces) {
        if ($pkg.workspaces -is [System.Array]) {
            $workspaces = (@($pkg.workspaces | ForEach-Object { "``$_``" }) -join "、")
        } elseif ($pkg.workspaces.packages) {
            $workspaces = (@($pkg.workspaces.packages | ForEach-Object { "``$_``" }) -join "、")
        }
        if ([string]::IsNullOrWhiteSpace($workspaces)) {
            $workspaces = "未声明"
        }
    }

    $scriptLines = @()
    if ($pkg.scripts) {
        foreach ($script in ($pkg.scripts.PSObject.Properties | Sort-Object Name)) {
            $scriptLines += "| ``$($script.Name)`` | ``$($script.Value)`` |"
        }
    }
    if ($scriptLines.Count -eq 0) {
        $scriptLines += "| 未声明 |  |"
    }

    @"
- package name：$name
- package version：$versionText
- package type：$type
- packageManager 字段：$packageManagerField
- workspaces：$workspaces

### package scripts

| script | command |
| --- | --- |
$($scriptLines -join "`r`n")

### dependencies

- dependencies：$(Format-DependencyNames $pkg.dependencies)
- devDependencies：$(Format-DependencyNames $pkg.devDependencies)
- peerDependencies：$(Format-DependencyNames $pkg.peerDependencies)
"@
}

function New-ProjectAdapterContent {
    $generatedAt = (Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ")
    $projectName = Split-Path -Leaf $ProjectRoot
    $stackFiles = Get-DetectedStackFiles
    $commonDirs = Get-DetectedCommonDirs
    $packageManager = Get-PackageManager
    $nodeVersions = Get-NodeVersionSummary
    $packageSection = Get-PackageJsonSection
    $ownerType = Get-WorkspaceOwnerType
    $childProjectsYaml = Get-ChildProjectsYaml
    $openSpec = if (Test-Path -LiteralPath (Join-Path $ProjectRoot "openspec") -PathType Container) { "已检测到 ``openspec/``" } else { "未检测到 ``openspec/``" }
    $monorepo = Get-MonorepoSummary
    $sddRoot = if (Test-Path -LiteralPath (Join-Path $ProjectRoot "openspec") -PathType Container) { "openspec/changes" } else { "docs/sdd" }
    $prdRoot = "docs/PRD"
    if (-not (Test-Path -LiteralPath (Join-Path $ProjectRoot "docs/PRD") -PathType Container) -and (Test-Path -LiteralPath (Join-Path $ProjectRoot "PRD") -PathType Container)) {
        $prdRoot = "PRD"
    }

    @"
# 项目适配说明

本文件由 Team-Intelligence-Center bootstrap 在首次接入时生成。现有文件归项目维护，普通安装与升级不会覆盖；请使用 ``project-adapter-maintainer`` 补全、审计、迁移或修复。

生成时间：$generatedAt
项目标识：``$projectName``
项目根：当前仓库根（安装脚本不写入本机绝对路径）

## 项目上下文索引

结构状态：discovery-required。首次接入的自动探测只生成线索，不能证明已完成
项目梳理。编码前按 Workflow/core.md §1.2 核实模块职责与依赖，并链接已有的
架构/领域、产品基线/计划、契约/交接、样本/验证和运行/恢复事实源。

$(Get-EngineeringSources)

## 项目画像

- 产品 / 服务：待补充
- 主要用户：待补充
- 技术栈文件：$stackFiles
- 主要模块目录：$commonDirs
- 包管理器推断：$packageManager
- Node 版本声明：$nodeVersions
- 部署目标：待补充

## Node / 前端项目详情

$packageSection

## 项目关系

- OpenSpec：$openSpec
- Monorepo / 多仓线索：$monorepo
- 规则入口：bootstrap 会生成或更新项目根 ``AGENTS.md``

## 产物归属与落盘

请按真实情况维护。父工作区、多子项目、独立项目或多仓联动时，AI 以这里的归属为准；未确认项写“待确认”。

````yaml
artifact_ownership:
  owner_type: $ownerType # workspace | project | subproject | external
  owner_id: "$projectName"
  parent_workspace: ""
  child_projects:$childProjectsYaml
  related_repositories: []
artifact_roots:
  sdd_root: "$sddRoot"
  tdd_evidence_root: "docs/test-evidence"
  prd_root: "$prdRoot"
  prd_draft_root: "$prdRoot/drafts"
  walkthrough_root: "docs/walkthroughs"
  memory_root: "ai-harness/memory"
verification:
  e2e:
    policy: risk-based # disabled | risk-based | required
    runner: project-native # project-native | playwright-test | api-suite | manual-assisted | 待确认
    exploration_provider: host-native # host-native | project-native | playwright-cli | playwright-mcp | midscene | manual-assisted | 待确认
    exploration_command: ""
    environment: "待确认" # local | test | staging | external | 待确认
    start_command: ""
    readiness_command: ""
    test_command: ""
    smoke_command: ""
    browser_config_path: "" # 项目相对路径；浏览器与视口以该配置为准
    mock_policy: "待确认" # none | ui-only | mixed | 待确认
    mock_scope: []
    base_url: ""
    test_root: ""
    evidence_root: "docs/test-evidence"
    report_path: "" # 项目相对路径；原始报告需脱敏再进入证据目录
    auth_mode: "待确认" # none | fixture | storage-state | interactive | external | 待确认
    auth_state_path: ""
    auth_state_policy: local-only
    data_strategy: "待确认" # isolated | seeded | disposable | external | 待确认
    setup_command: ""
    cleanup_command: ""
    core_journeys: []
git_policy:
  profile: tic-gitflow-v1
  authoritative_remote: origin
  protected_branches: [master, develop]
  direct_commit_policy: deny
  direct_push_policy: deny
  force_push_policy: deny
  branch_name_policy: type-kebab-v1
  commit_message_policy: conventional-chinese-v1
release_ownership:
  owner_type: "待确认" # workspace | project | subproject | external | 待确认
  owner_id: "待确认"
  release_registry_root: "docs/releases"
  version_policy: independent # shared | independent | external
  version_format: three-digit-patch # semver | three-digit-patch | calendar | custom
  branch_strategy: gitflow # trunk | gitflow | project-defined
  feature_base: develop
  release_base: develop
  release_target: master
  hotfix_base: master
  tag_policy: no-v-prefix # preserve-existing | no-v-prefix | v-prefix | custom
  tag_type: annotated
  back_merge_target: develop
  deployment_source: tag # 正式发布来源，按项目确认的例外调整
  deployment_trigger: "待确认" # tag-push | manual-pipeline | external，按实际流水线核实
````

E2E 字段为空或为“待确认”时表示尚未从项目证据确认，不是要求 AI 猜测命令。``auth_state_path`` 只能记录项目相对路径，``auth_state_policy=local-only`` 要求认证状态保持本地并 gitignored；现有 adapter 升级时使用 ``project-adapter-maintainer(mode=migrate)`` 保护性补齐。

``exploration_provider`` 记录探索与排查工具，``runner`` 记录可重复套件；默认值仅表示
选择策略，工具是否可用须核实。命令从项目实际入口提取，浏览器与视口链接配置，
mock 范围随证据披露。工具选择和回归形成方法见规则源 ``Skills/e2e-verification.md``。

落档规则见解析出的规则源 Workflow/artifacts.md：PRD 按产品、SDD/任务按 change-id、
证据按 change-id/runs/run-id、发布按版本组织。以上路径仅为新 adapter 的默认索引；
已有自定义目录由项目维护者保留，不自动创建空执行文件。

## 常用命令

请以项目真实命令为准。若上方 package scripts 已列出命令，优先使用其中的 lint、typecheck、test、build。

````bash
# 安装依赖

# lint

# 类型检查

# 测试

# 构建
````

## 模块地图

| 区域 | 路径 | 说明 |
| --- | --- | --- |
| 前端 | 待补充 |  |
| 后端 | 待补充 |  |
| 测试 | 待补充 |  |
| 文档 | 待补充 |  |

## 风险边界

列出需要额外谨慎、人工确认或回滚方案的区域：

- 认证 / 权限：待补充
- 支付 / 资金：待补充
- 数据迁移：待补充
- 生产配置：待补充
- 外部集成：待补充

## 本地决策

记录未来 AI 会话必须延续的项目级决策：

-
"@
}

function Install-ProjectAdapter {
    $destination = Join-Path $ProjectRoot "ai-harness/project-adapter.md"
    $relative = $destination.Substring($ProjectRoot.Length).TrimStart([char[]]@('\', '/'))
    if ((Test-Path -LiteralPath $destination) -and -not $RegenerateAdapter) {
        Add-Plan "preserve existing $relative; use project-adapter-maintainer to audit or migrate it"
        return
    }

    if (Test-Path -LiteralPath $destination) {
        Add-Plan "overwrite $relative with detected project profile and backup"
    } else {
        Add-Plan "create $relative with detected project profile"
    }

    if (-not $DryRun) {
        $destDir = Split-Path -Parent $destination
        New-Item -ItemType Directory -Force -Path $destDir | Out-Null
        if (Test-Path -LiteralPath $destination) {
            Backup-File $destination
        }
        Set-Content -LiteralPath $destination -Value (New-ProjectAdapterContent) -Encoding UTF8
    }
}

function Write-LockFile {
    $target = Join-Path $ProjectRoot ".tic-rules.lock"
    if ($RulesSourceMode -eq 'local_config' -and (Test-Path -LiteralPath $target)) {
        if (@(Get-Content -LiteralPath $target -Encoding UTF8 | Where-Object { $_ -match '^rules_path=.+$' }).Count -gt 0) {
            Add-Plan "preserve project-relative fallback in .tic-rules.lock"
            return
        }
    }
    Add-Plan "write .tic-rules.lock"
    if (-not $DryRun) {
        $contentLines = @(
            "managed_by=team-intelligence-center",
            "version=2",
            "rules_version=$Version",
            "package_id=$PackageId",
            "install_mode=minimal",
            "rules_source=$RulesSourceMode",
            "rules_path=$RulesProjectPath",
            "local_config=.tic-rules.local"
        )
        if (Test-Path -LiteralPath $target) {
            $knownKeys = @(
                "managed_by",
                "version",
                "rules_version",
                "package_id",
                "install_mode",
                "rules_source",
                "rules_path",
                "local_config"
            )
            foreach ($line in Get-Content -LiteralPath $target -Encoding UTF8) {
                if ([string]::IsNullOrWhiteSpace($line)) {
                    continue
                }
                $key = ($line -split "=", 2)[0]
                if ($knownKeys -notcontains $key) {
                    $contentLines += $line
                }
            }
        }
        $content = ($contentLines -join "`r`n") + "`r`n"
        Set-Content -LiteralPath $target -Value $content -Encoding UTF8
    }
}

function Assert-LocalConfig {
    $target = Join-Path $ProjectRoot ".tic-rules.local"
    if ((Get-Item -LiteralPath (Join-Path $ProjectRoot ".tic-rules.lock") -Force -ErrorAction SilentlyContinue).LinkType) {
        throw "Linked .tic-rules.lock is project-owned; preserve its shared source."
    }
    $item = Get-Item -LiteralPath $target -Force -ErrorAction SilentlyContinue
    if ($null -ne $item -and $item.LinkType -eq "SymbolicLink") {
        $lines = if (Test-Path -LiteralPath $target -PathType Leaf) { @(Get-Content -LiteralPath $target -Encoding UTF8) } else { @() }
        if ($lines -ccontains "rules_dir=$RulesDir" -and $lines -ccontains "rules_source=$RulesSourceMode") {
            return
        }
        throw "Linked .tic-rules.local does not match the requested source; preserve it and update its owner explicitly."
    }
}

function Write-LocalConfig {
    $target = Join-Path $ProjectRoot ".tic-rules.local"
    Assert-LocalConfig
    $item = Get-Item -LiteralPath $target -Force -ErrorAction SilentlyContinue
    if ($null -ne $item -and $item.LinkType -eq "SymbolicLink") {
        Add-Plan "preserve matching symlink .tic-rules.local and its shared owner file"
        return
    }
    if ($null -ne $item) {
        $lines = @(Get-Content -LiteralPath $target -Encoding UTF8)
        if ($lines -ccontains "rules_dir=$RulesDir" -and $lines -ccontains "rules_source=$RulesSourceMode" -and
            $lines -ccontains "rules_path=$RulesProjectPath") {
            Add-Plan "preserve matching .tic-rules.local"
            return
        }
    }
    Add-Plan "write .tic-rules.local"
    if (-not $DryRun) {
        $updatedAt = (Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ")
        $content = @"
# Local Team-Intelligence-Center resolver.
# This file is machine-specific and must not be committed.
rules_dir=$RulesDir
rules_source=$RulesSourceMode
rules_path=$RulesProjectPath
updated_at=$updatedAt
"@
        if (Test-Path -LiteralPath $target) {
            Backup-File $target
            $extra = @(Get-Content -LiteralPath $target -Encoding UTF8 | Where-Object {
                $_ -notmatch '^(rules_dir|rules_source|rules_path|updated_at)=' -and
                $_ -ne '# Local Team-Intelligence-Center resolver.' -and
                $_ -ne '# This file is machine-specific and must not be committed.' -and
                -not [string]::IsNullOrWhiteSpace($_)
            })
            if ($extra.Count -gt 0) { $content += "`n" + ($extra -join "`n") }
        }
        Set-Content -LiteralPath $target -Value $content -Encoding UTF8
    }
}

function Ensure-GitignoreLocalConfig {
    $target = Join-Path $ProjectRoot ".gitignore"
    $needsHeader = $true
    $needsLocal = $true
    $needsBackups = $true
    $needsAgentRuns = $true
    $needsTicLocal = $true

    if (Test-Path -LiteralPath $target) {
        $lines = @(Get-Content -LiteralPath $target -Encoding UTF8)
        $needsHeader = -not (
            ($lines -contains "# Team-Intelligence-Center local files") -or
            ($lines -contains ".tic-rules.local") -or
            ($lines -contains ".tic-backups/")
        )
        $needsLocal = -not ($lines -contains ".tic-rules.local")
        $needsBackups = -not ($lines -contains ".tic-backups/")
        $needsAgentRuns = -not ($lines -contains ".tic/agent-runs/")
        $needsTicLocal = -not ($lines -contains ".tic/local/")
    }

    if (-not $needsLocal -and -not $needsBackups -and -not $needsAgentRuns -and -not $needsTicLocal) {
        Add-Plan "skip .gitignore TIC local entries"
        return
    }

    if (Test-Path -LiteralPath $target) {
        Add-Plan "append TIC local entries to .gitignore"
    } else {
        Add-Plan "create .gitignore with TIC local entries"
    }

    if (-not $DryRun) {
        $existing = ""
        if (Test-Path -LiteralPath $target) {
            Backup-File $target
            $existing = (Get-Content -LiteralPath $target -Raw -Encoding UTF8).TrimEnd()
        }

        $additions = New-Object System.Collections.Generic.List[string]
        if ($needsHeader) { [void]$additions.Add("# Team-Intelligence-Center local files") }
        if ($needsLocal) { [void]$additions.Add(".tic-rules.local") }
        if ($needsBackups) { [void]$additions.Add(".tic-backups/") }
        if ($needsAgentRuns) { [void]$additions.Add(".tic/agent-runs/") }
        if ($needsTicLocal) { [void]$additions.Add(".tic/local/") }

        $content = if ([string]::IsNullOrWhiteSpace($existing)) {
            ($additions -join "`r`n") + "`r`n"
        } else {
            $existing + "`r`n`r`n" + ($additions -join "`r`n") + "`r`n"
        }
        Set-Content -LiteralPath $target -Value $content -Encoding UTF8
    }
}

function Add-GitDurabilityWarning {
    if ($DryRun -or -not (Get-Command git -ErrorAction SilentlyContinue)) {
        return
    }

    & git -C $ProjectRoot rev-parse --is-inside-work-tree *> $null
    if ($LASTEXITCODE -ne 0) {
        return
    }

    $statusOutput = @(& git -C $ProjectRoot status --short -- AGENTS.md .tic-rules.lock .codex/skills/release-train-handoff .codex/skills/git-flow-operator 2> $null)
    if ($LASTEXITCODE -eq 0 -and $statusOutput.Count -gt 0) {
        Add-Plan "WARNING: TIC entrypoint changes remain uncommitted; checkout or stash can restore legacy project-local skills until the project records these changes"
    }
}

Assert-LocalConfig
Remove-LegacyTicCodexSkills
Merge-Agents
Install-TemplateFile (Join-Path $PackageRoot "templates/docs/ai-rules-usage.md") (Join-Path $ProjectRoot "docs/ai-rules-usage.md")
Install-TemplateFile (Join-Path $PackageRoot "templates/tool-rules/cursorrules.md") (Join-Path $ProjectRoot ".cursorrules")
Install-TemplateFile (Join-Path $PackageRoot "templates/tool-rules/windsurfrules.md") (Join-Path $ProjectRoot ".windsurfrules")
Install-TemplateFile (Join-Path $PackageRoot "templates/tool-rules/rules/team-intelligence-center.md") (Join-Path (Join-Path $ProjectRoot ".rules") "team-intelligence-center.md")
Install-ProjectAdapter
Install-TemplateFile (Join-Path $PackageRoot "templates/ai-harness/agent-session-protocol.md") (Join-Path (Join-Path $ProjectRoot "ai-harness") "agent-session-protocol.md")
Install-PreservedTemplateFile (Join-Path (Join-Path $PackageRoot "templates/ai-harness/memory") "README.md") (Join-Path (Join-Path (Join-Path $ProjectRoot "ai-harness") "memory") "README.md")
Install-PreservedTemplateFile (Join-Path (Join-Path $PackageRoot "templates/ai-harness/memory") "design-principles.md") (Join-Path (Join-Path (Join-Path $ProjectRoot "ai-harness") "memory") "design-principles.md")
Install-PreservedTemplateFile (Join-Path (Join-Path $PackageRoot "templates/ai-harness/memory") "project-goals.md") (Join-Path (Join-Path (Join-Path $ProjectRoot "ai-harness") "memory") "project-goals.md")
Install-PreservedTemplateFile (Join-Path (Join-Path $PackageRoot "templates/ai-harness/memory") "project-context.md") (Join-Path (Join-Path (Join-Path $ProjectRoot "ai-harness") "memory") "project-context.md")
Install-PreservedTemplateFile (Join-Path (Join-Path $PackageRoot "templates/ai-harness/memory") "decision-log.md") (Join-Path (Join-Path (Join-Path $ProjectRoot "ai-harness") "memory") "decision-log.md")
Install-PreservedTemplateFile (Join-Path (Join-Path $PackageRoot "templates/ai-harness/memory") "runbooks.md") (Join-Path (Join-Path (Join-Path $ProjectRoot "ai-harness") "memory") "runbooks.md")
Install-PreservedTemplateFile (Join-Path (Join-Path $PackageRoot "templates/ai-harness/memory") "team-collaboration.md") (Join-Path (Join-Path (Join-Path $ProjectRoot "ai-harness") "memory") "team-collaboration.md")
Write-LockFile
Write-LocalConfig
Ensure-GitignoreLocalConfig
Add-GitDurabilityWarning

Write-Host "Team-Intelligence-Center bootstrap plan for ${ProjectRoot}:"
foreach ($item in $Planned) {
    Write-Host "  - $item"
}

if ($DryRun) {
    Write-Host ""
    Write-Host "Dry run only. No files changed."
    exit 0
}

Write-Host ""
Write-Host "Bootstrap complete."
