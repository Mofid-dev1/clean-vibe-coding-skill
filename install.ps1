<#
.SYNOPSIS
  Install the clean-vibe-coding skill for one or more AI coding agents.
.EXAMPLE
  .\install.ps1 -Target claude -Scope global
  .\install.ps1 -Target codex -Scope project -ProjectDir "C:\path\to\repo"
  .\install.ps1 -Target all -Scope project -ProjectDir "C:\path\to\repo" -WithTemplates -Mode solo
  .\install.ps1 -Target all -Scope project -ProjectDir "C:\path\to\repo" -WithTemplates -Mode team
  .\install.ps1 -Target all -Scope global
#>
param(
  [ValidateSet('antigravity', 'claude', 'codex', 'cursor', 'copilot', 'gemini', 'agents', 'opencode', 'all')]
  [string]$Target = 'all',

  [ValidateSet('global', 'project')]
  [string]$Scope = 'global',

  [string]$ProjectDir = (Get-Location).Path,

  [switch]$WithTemplates,

  [ValidateSet('solo', 'team', 'enterprise')]
  [string]$Mode = 'team'
)

$ErrorActionPreference = 'Stop'
$SkillName = 'clean-vibe-coding'
$SourceDir = Join-Path $PSScriptRoot "skills\$SkillName"

if (-not (Test-Path (Join-Path $SourceDir 'SKILL.md'))) {
  throw "Skill source not found at: $SourceDir"
}

$GlobalPaths = @{
  antigravity = Join-Path $HOME ".gemini\config\skills\$SkillName"
  claude      = Join-Path $HOME ".claude\skills\$SkillName"
  codex       = Join-Path $HOME ".codex\skills\$SkillName"
  cursor      = Join-Path $HOME ".cursor\skills\$SkillName"
  copilot     = Join-Path $HOME ".copilot\skills\$SkillName"
  gemini      = Join-Path $HOME ".gemini\skills\$SkillName"
  agents      = Join-Path $HOME ".agents\skills\$SkillName"
  opencode    = Join-Path $HOME ".config\opencode\skills\$SkillName"
}

$ProjectPaths = @{
  antigravity = Join-Path $ProjectDir ".agents\skills\$SkillName"
  claude      = Join-Path $ProjectDir ".claude\skills\$SkillName"
  codex       = Join-Path $ProjectDir ".agents\skills\$SkillName"
  cursor      = Join-Path $ProjectDir ".cursor\skills\$SkillName"
  copilot     = Join-Path $ProjectDir ".github\skills\$SkillName"
  gemini      = Join-Path $ProjectDir ".gemini\skills\$SkillName"
  agents      = Join-Path $ProjectDir ".agents\skills\$SkillName"
  opencode    = Join-Path $ProjectDir ".opencode\skills\$SkillName"
}

$PathMap = if ($Scope -eq 'global') { $GlobalPaths } else { $ProjectPaths }
$Selected = if ($Target -eq 'all') {
  @('antigravity', 'claude', 'codex', 'cursor', 'copilot', 'gemini', 'agents', 'opencode')
} else {
  @($Target)
}

$InstalledDestinations = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)

foreach ($Agent in $Selected) {
  $Dest = $PathMap[$Agent]
  if (-not $InstalledDestinations.Add($Dest)) {
    continue
  }
  $Parent = Split-Path -Parent $Dest
  New-Item -ItemType Directory -Force -Path $Parent | Out-Null
  if (Test-Path $Dest) {
    Remove-Item -Recurse -Force -Path $Dest
  }
  Copy-Item -Recurse -Force -Path $SourceDir -Destination $Dest
  Write-Host "[OK] Installed ($Scope) -> $Dest"
}

if ($WithTemplates) {
  if ($Scope -ne 'project') {
    Write-Host "[SKIP] -WithTemplates only applies when -Scope is 'project' (skipped for global scope)."
  } else {
    $TemplatesDir = Join-Path $PSScriptRoot 'templates'
    $TemplateMappings = @(
      @{ Source = 'AGENTS.md'; Dest = 'AGENTS.md' }
    )
    if ($Mode -ne 'solo') {
      $TemplateMappings += @(
        @{ Source = 'pull_request_template.md'; Dest = '.github\PULL_REQUEST_TEMPLATE.md' },
        @{ Source = 'ADR_TEMPLATE.md';          Dest = 'docs\decisions\0000-template.md' },
        @{ Source = 'SECURITY_CHECKLIST.md';    Dest = 'docs\security-checklist.md' },
        @{ Source = 'ci-quality-gate.yml';      Dest = '.github\workflows\clean-vibe-gate.yml' }
      )
    }

    foreach ($Map in $TemplateMappings) {
      $SrcFile = Join-Path $TemplatesDir $Map.Source
      $DstFile = Join-Path $ProjectDir $Map.Dest

      if (-not (Test-Path -LiteralPath $SrcFile -PathType Leaf)) {
        Write-Host "[WARN] Template source not found, skipping -> $SrcFile"
        continue
      }
      if (Test-Path -LiteralPath $DstFile) {
        Write-Host "[SKIP] Exists (kept unchanged) -> $DstFile"
        continue
      }
      $DstParent = Split-Path -Parent $DstFile
      New-Item -ItemType Directory -Force -Path $DstParent | Out-Null
      Copy-Item -LiteralPath $SrcFile -Destination $DstFile
      Write-Host "[OK] Copied template -> $DstFile"
    }

    # Generate .cvcrc.json tailored to -Mode (non-destructive)
    $CvcConfigDst = Join-Path $ProjectDir '.cvcrc.json'
    if (Test-Path -LiteralPath $CvcConfigDst) {
      Write-Host "[SKIP] Exists (kept unchanged) -> $CvcConfigDst"
    } else {
      $strictJson = if ($Mode -eq 'enterprise') { 'true' } else { 'false' }
      $lintersJson = if ($Mode -eq 'solo') { 'false' } else { 'true' }
      $cvcJson = "{`n  `"mode`": `"$Mode`",`n  `"maxPrLines`": 400,`n  `"strict`": $strictJson,`n  `"runLinters`": $lintersJson,`n  `"excludePaths`": []`n}`n"
      [System.IO.File]::WriteAllText($CvcConfigDst, $cvcJson, (New-Object System.Text.UTF8Encoding($false)))
      Write-Host "[OK] Created config (mode=$Mode) -> $CvcConfigDst"
    }
  }
}
