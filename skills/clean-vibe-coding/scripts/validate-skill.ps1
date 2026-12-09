<#
.SYNOPSIS
  Validates the clean-vibe-coding skill package structure, frontmatter, links, and line endings.
.DESCRIPTION
  Runs automated validation checks on the clean-vibe-coding skill package:
    1. SKILL.md exists and starts with valid YAML frontmatter containing name: and description:
    2. SKILL.md stays concise (<= 120 lines by default) for token-efficient auto-routing
    3. Every relative link in SKILL.md (./workflows|references|scripts/...) and workflows/*.md (../references|scripts/...) resolves
    4. Every workflow file under workflows/*.md stays concise (<= 90 lines by default)
    5. Every .sh file has strict Unix LF line endings (zero CR / 0x0D bytes)
  Exits 0 if all checks pass, 1 on any failure.
.EXAMPLE
  .\validate-skill.ps1
  .\validate-skill.ps1 -SkillDir "C:\path\to\skills\clean-vibe-coding" -MaxLines 120
#>
param(
  [string]$SkillDir = (Split-Path -Parent $PSScriptRoot),

  [int]$MaxLines = 120,

  [int]$MaxWorkflowLines = 90
)

$ErrorActionPreference = 'Stop'

if ($MaxLines -lt 1) {
  Write-Error "MaxLines must be a positive integer."
  exit 1
}

$SkillDir = (Resolve-Path -Path $SkillDir).Path
$SkillFile = Join-Path $SkillDir 'SKILL.md'

$Failures = [System.Collections.Generic.List[string]]::new()
$Results  = [System.Collections.Generic.List[hashtable]]::new()

function Add-CheckResult {
  param(
    [string]$Name,
    [ValidateSet('PASS', 'FAIL')]
    [string]$Status,
    [string]$Summary,
    [string[]]$Details = @()
  )
  $Results.Add(@{
    Name    = $Name
    Status  = $Status
    Summary = $Summary
    Details = $Details
  })
  if ($Status -eq 'FAIL') {
    $Failures.Add("$Name : $Summary")
  }
}

# -----------------------------------------------------------------------------
# Check 1: SKILL.md exists & valid YAML frontmatter with name: and description:
# -----------------------------------------------------------------------------
$RawContent = ''
$Lines = @()

if (-not (Test-Path -LiteralPath $SkillFile -PathType Leaf)) {
  Add-CheckResult -Name 'SKILL.md Exists' -Status 'FAIL' -Summary "Missing $SkillFile"
} else {
  Add-CheckResult -Name 'SKILL.md Exists' -Status 'PASS' -Summary "Found $SkillFile"
  $RawContent = [System.IO.File]::ReadAllText($SkillFile)
  $Lines = @($RawContent -split "`r?`n")
  # Strip single trailing empty element produced by final newline
  if ($Lines.Count -gt 0 -and $Lines[$Lines.Count - 1] -eq '') {
    if ($Lines.Count -eq 1) {
      $Lines = @()
    } else {
      $Lines = @($Lines[0..($Lines.Count - 2)])
    }
  }
}

if ($Lines.Count -gt 0) {
  $fmErrors = [System.Collections.Generic.List[string]]::new()
  if ($Lines[0].Trim() -ne '---') {
    $fmErrors.Add("Line 1 must be '---' to start YAML frontmatter")
  } else {
    $closingIdx = -1
    for ($i = 1; $i -lt $Lines.Count; $i++) {
      if ($Lines[$i].Trim() -eq '---') {
        $closingIdx = $i
        break
      }
    }
    if ($closingIdx -lt 0) {
      $fmErrors.Add("Missing closing '---' for YAML frontmatter")
    } else {
      $fmLines = if ($closingIdx -gt 1) { @($Lines[1..($closingIdx - 1)]) } else { @() }
      $hasName = $false
      $hasDescription = $false
      for ($j = 0; $j -lt $fmLines.Count; $j++) {
        $fl = $fmLines[$j]
        if ($fl -match '^name\s*:\s*(\S.+)$') {
          $hasName = $true
        }
        if ($fl -match '^description\s*:\s*(.*)$') {
          $val = $Matches[1].Trim()
          if ($val -match '^[>|][-+]?$') {
            # Multi-line YAML scalar: ensure at least one indented non-empty line follows
            if (($j + 1) -lt $fmLines.Count -and $fmLines[$j + 1] -match '^\s+\S') {
              $hasDescription = $true
            }
          } elseif (-not [string]::IsNullOrWhiteSpace($val)) {
            $hasDescription = $true
          }
        }
      }
      if (-not $hasName) { $fmErrors.Add("Frontmatter missing non-empty 'name:' field") }
      if (-not $hasDescription) { $fmErrors.Add("Frontmatter missing non-empty 'description:' field") }
    }
  }

  if ($fmErrors.Count -gt 0) {
    Add-CheckResult -Name 'YAML Frontmatter' -Status 'FAIL' `
      -Summary "Invalid YAML frontmatter in SKILL.md" `
      -Details $fmErrors.ToArray()
  } else {
    Add-CheckResult -Name 'YAML Frontmatter' -Status 'PASS' `
      -Summary "Valid frontmatter with name: and description:"
  }

  # ---------------------------------------------------------------------------
  # Check 2: Conciseness (<= MaxLines)
  # ---------------------------------------------------------------------------
  $lineCount = $Lines.Count
  if ($lineCount -le $MaxLines) {
    Add-CheckResult -Name 'SKILL.md Conciseness' -Status 'PASS' `
      -Summary "$lineCount lines (limit <= $MaxLines)"
  } else {
    Add-CheckResult -Name 'SKILL.md Conciseness' -Status 'FAIL' `
      -Summary "$lineCount lines exceeds progressive-disclosure limit of $MaxLines"
  }

  # ---------------------------------------------------------------------------
  # Check 3: Relative links in SKILL.md and workflows/*.md
  # ---------------------------------------------------------------------------
  $linkMatches = [regex]::Matches($RawContent, '\./(?:workflows|references|scripts)/[A-Za-z0-9._/\-]+')
  $uniqueLinks = [System.Collections.Generic.List[string]]::new()
  $seenLinks = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::Ordinal)

  foreach ($m in $linkMatches) {
    $rel = $m.Value.TrimEnd('.')
    if ($rel -match '^([^#]+)#') {
      $rel = $Matches[1]
    }
    if ($seenLinks.Add($rel)) {
      $uniqueLinks.Add($rel)
    }
  }

  $brokenLinks = [System.Collections.Generic.List[string]]::new()
  foreach ($rel in $uniqueLinks) {
    $cleanRel = $rel.TrimStart('.').TrimStart('/') -replace '/', [System.IO.Path]::DirectorySeparatorChar
    $targetPath = Join-Path $SkillDir $cleanRel
    if (-not (Test-Path -LiteralPath $targetPath -PathType Leaf)) {
      $brokenLinks.Add("SKILL.md: $rel -> missing ($targetPath)")
    }
  }

  # Also check ../references/... and ../scripts/... links inside workflows/*.md
  $WorkflowsDir = Join-Path $SkillDir 'workflows'
  $WorkflowFiles = @()
  $wfLinkCount = 0
  if (Test-Path -LiteralPath $WorkflowsDir -PathType Container) {
    $WorkflowFiles = @(Get-ChildItem -Path $WorkflowsDir -Filter '*.md' -File | Sort-Object Name)
    foreach ($wf in $WorkflowFiles) {
      $wfRaw = [System.IO.File]::ReadAllText($wf.FullName)
      $wfMatches = [regex]::Matches($wfRaw, '\.\./(?:references|scripts)/[A-Za-z0-9._/\-]+')
      $seenWf = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::Ordinal)
      foreach ($m in $wfMatches) {
        $rel = $m.Value.TrimEnd('.')
        if ($rel -match '^([^#]+)#') { $rel = $Matches[1] }
        if ($seenWf.Add($rel)) {
          $wfLinkCount++
          $cleanRel = $rel.Substring(3) -replace '/', [System.IO.Path]::DirectorySeparatorChar
          $targetPath = Join-Path $SkillDir $cleanRel
          if (-not (Test-Path -LiteralPath $targetPath -PathType Leaf)) {
            $brokenLinks.Add("workflows/$($wf.Name): $rel -> missing ($targetPath)")
          }
        }
      }
    }
  }

  $totalCheckedLinks = $uniqueLinks.Count + $wfLinkCount
  if ($brokenLinks.Count -gt 0) {
    Add-CheckResult -Name 'Relative Links' -Status 'FAIL' `
      -Summary "$($brokenLinks.Count) broken link(s) out of $totalCheckedLinks checked" `
      -Details $brokenLinks.ToArray()
  } else {
    Add-CheckResult -Name 'Relative Links' -Status 'PASS' `
      -Summary "All $totalCheckedLinks relative link(s) resolved (SKILL.md + workflows)"
  }

  # ---------------------------------------------------------------------------
  # Check 4: Workflow Conciseness Budget (each workflows/*.md <= MaxWorkflowLines)
  # ---------------------------------------------------------------------------
  if ($WorkflowFiles.Count -eq 0) {
    Add-CheckResult -Name 'Workflow Token Budget' -Status 'FAIL' `
      -Summary "No workflow modules found under $WorkflowsDir"
  } else {
    $oversizedWf = [System.Collections.Generic.List[string]]::new()
    $maxObservedWf = 0
    foreach ($wf in $WorkflowFiles) {
      $wfLines = @(([System.IO.File]::ReadAllText($wf.FullName)) -split "`r?`n")
      if ($wfLines.Count -gt 0 -and $wfLines[$wfLines.Count - 1] -eq '') {
        $wfCount = $wfLines.Count - 1
      } else {
        $wfCount = $wfLines.Count
      }
      if ($wfCount -gt $maxObservedWf) { $maxObservedWf = $wfCount }
      if ($wfCount -gt $MaxWorkflowLines) {
        $oversizedWf.Add("workflows/$($wf.Name): $wfCount lines (limit <= $MaxWorkflowLines)")
      }
    }
    if ($oversizedWf.Count -gt 0) {
      Add-CheckResult -Name 'Workflow Token Budget' -Status 'FAIL' `
        -Summary "$($oversizedWf.Count) workflow(s) exceed $MaxWorkflowLines lines" `
        -Details $oversizedWf.ToArray()
    } else {
      Add-CheckResult -Name 'Workflow Token Budget' -Status 'PASS' `
        -Summary "All $($WorkflowFiles.Count) workflow(s) concise (max $maxObservedWf lines <= $MaxWorkflowLines)"
    }
  }
}

# -----------------------------------------------------------------------------
# Check 4: Zero CRLF (\r / 0x0D) bytes in all .sh files
# -----------------------------------------------------------------------------
$ShFiles = [System.Collections.Generic.List[string]]::new()
$SeenSh = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)

foreach ($f in (Get-ChildItem -Path $SkillDir -Filter '*.sh' -Recurse -File -ErrorAction SilentlyContinue)) {
  if ($SeenSh.Add($f.FullName)) { $ShFiles.Add($f.FullName) }
}

# If running inside the skill repository (<repo>/skills/clean-vibe-coding), also check repo-level .sh files
$ParentDir = Split-Path -Parent $SkillDir
if ((Split-Path -Leaf $ParentDir) -ieq 'skills') {
  $RepoRoot = Split-Path -Parent $ParentDir
  $RepoInstallSh = Join-Path $RepoRoot 'install.sh'
  if (Test-Path -LiteralPath $RepoInstallSh -PathType Leaf) {
    if ($SeenSh.Add($RepoInstallSh)) { $ShFiles.Add($RepoInstallSh) }
  }
}

$CrlfFiles = [System.Collections.Generic.List[string]]::new()
foreach ($shPath in $ShFiles) {
  $bytes = [System.IO.File]::ReadAllBytes($shPath)
  $crCount = 0
  foreach ($b in $bytes) {
    if ($b -eq 13) { $crCount++ }
  }
  if ($crCount -gt 0) {
    $CrlfFiles.Add("$shPath ($crCount CR byte(s))")
  }
}

if ($CrlfFiles.Count -gt 0) {
  Add-CheckResult -Name 'Shell LF Endings' -Status 'FAIL' `
    -Summary "$($CrlfFiles.Count) .sh file(s) contain CR (0x0D) bytes" `
    -Details $CrlfFiles.ToArray()
} else {
  Add-CheckResult -Name 'Shell LF Endings' -Status 'PASS' `
    -Summary "All $($ShFiles.Count) .sh file(s) have clean Unix LF endings (0 CR bytes)"
}

# -----------------------------------------------------------------------------
# Render Report
# -----------------------------------------------------------------------------
Write-Host ""
Write-Host "=== Clean Vibe Coding -- Skill Validator ==="
Write-Host "SkillDir : $SkillDir"
Write-Host ""

foreach ($r in $Results) {
  $tag = "[$($r.Status)]"
  $padded = $r.Name.PadRight(22)
  Write-Host "$tag $padded : $($r.Summary)"
  foreach ($d in $r.Details) {
    Write-Host "       - $d"
  }
}

Write-Host ""
if ($Failures.Count -gt 0) {
  Write-Host "Result   : FAIL ($($Failures.Count) failed check(s), exit 1)"
  exit 1
} else {
  Write-Host "Result   : PASS (exit 0)"
  exit 0
}
