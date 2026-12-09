<#
.SYNOPSIS
  Zero-dependency local and CI PR quality-gate script for Clean Vibe Coding.
.DESCRIPTION
  Inspects a Git diff (against a base ref, staged index, or working tree) and runs
  six automated health checks:
    1. PR Diff Size Budget (excluding lockfiles)
    2. Immutable Migrations Guard
    3. Secrets & .env Guard
    4. Dependency Manifest Audit
    5. Debug / Risky Patterns Scan
    6. Test Hygiene Check
  Exits 0 on PASS or PASS WITH WARNINGS, and 1 on FAIL.
.EXAMPLE
  .\pr-health-check.ps1 -BaseRef main
  .\pr-health-check.ps1 -Staged
  .\pr-health-check.ps1 -BaseRef origin/main -MaxLines 400 -Strict
#>
param(
  [string]$BaseRef = '',

  [switch]$Staged,

  [int]$MaxLines = 400,

  [switch]$Strict,

  [switch]$RunLinters,

  [string]$RepoDir = (Get-Location).Path
)

$ErrorActionPreference = 'Stop'

# Optional .cvcrc.json config auto-loading (explicit CLI flags always override)
$MaxLinesProvided   = $PSBoundParameters.ContainsKey('MaxLines')
$StrictProvided     = $PSBoundParameters.ContainsKey('Strict')
$RunLintersProvided = $PSBoundParameters.ContainsKey('RunLinters')
$ConfigLabel        = ''
$ExcludePaths       = @()
$CvcConfigPath      = Join-Path $RepoDir '.cvcrc.json'

if (Test-Path -LiteralPath $CvcConfigPath -PathType Leaf) {
  try {
    $cfg = Get-Content -LiteralPath $CvcConfigPath -Raw | ConvertFrom-Json
    $cfgMode = if ($null -ne $cfg.mode -and -not [string]::IsNullOrWhiteSpace([string]$cfg.mode)) {
      ([string]$cfg.mode).Trim().ToLowerInvariant()
    } else {
      'solo'
    }
    if (-not $MaxLinesProvided -and $null -ne $cfg.maxPrLines) {
      $parsedMax = 0
      if ([int]::TryParse([string]$cfg.maxPrLines, [ref]$parsedMax) -and $parsedMax -ge 1) {
        $MaxLines = $parsedMax
      }
    }
    if (-not $StrictProvided) {
      if ($cfg.strict -eq $true -or $cfgMode -eq 'enterprise') {
        $Strict = [switch]::Present
      }
    }
    if (-not $RunLintersProvided -and $cfg.runLinters -eq $true) {
      $RunLinters = [switch]::Present
    }
    if ($null -ne $cfg.excludePaths) {
      $ExcludePaths = @($cfg.excludePaths | ForEach-Object { ([string]$_ -replace '\\', '/').TrimStart('./') } | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
    }
    $ConfigLabel = ".cvcrc.json (mode=$cfgMode)"
  } catch {
    Write-Warning "Could not parse ${CvcConfigPath}: $($_.Exception.Message)"
  }
}

if ($MaxLines -lt 1) {
  Write-Error "MaxLines must be a positive integer."
  exit 1
}

if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
  Write-Error "git is required but was not found on PATH."
  exit 1
}

function Invoke-Git {
  param(
    [string[]]$GitArgs,
    [switch]$IgnoreExitCode
  )
  $prevPref = $ErrorActionPreference
  $ErrorActionPreference = 'Continue'
  try {
    $output = & git -C $RepoDir -c core.quotepath=false @GitArgs 2>&1
    $code = $LASTEXITCODE
  } finally {
    $ErrorActionPreference = $prevPref
  }
  if (-not $IgnoreExitCode -and $code -ne 0) {
    $msg = ($output | Out-String).Trim()
    throw "git $($GitArgs -join ' ') failed (exit $code): $msg"
  }
  if ($null -eq $output) {
    return @()
  }
  return @($output | ForEach-Object { $_.ToString() })
}

function Test-GitRef {
  param([string]$Ref)
  $prevPref = $ErrorActionPreference
  $ErrorActionPreference = 'Continue'
  try {
    & git -C $RepoDir rev-parse --verify --quiet $Ref *> $null
    return ($LASTEXITCODE -eq 0)
  } finally {
    $ErrorActionPreference = $prevPref
  }
}

# Verify inside a git repository
$prevPref = $ErrorActionPreference
$ErrorActionPreference = 'Continue'
& git -C $RepoDir rev-parse --is-inside-work-tree *> $null
$inRepo = ($LASTEXITCODE -eq 0)
$ErrorActionPreference = $prevPref

if (-not $inRepo) {
  Write-Error "Not a Git repository: $RepoDir"
  exit 1
}

# Determine diff range/mode
$DiffArgs = @()
$ModeLabel = ''

if ($Staged) {
  $DiffArgs = @('--cached')
  $ModeLabel = 'staged (--cached)'
} elseif (-not [string]::IsNullOrWhiteSpace($BaseRef)) {
  if (-not (Test-GitRef $BaseRef)) {
    Write-Error "Base ref '$BaseRef' not found. Fetch it first (e.g. git fetch origin) or pass a valid ref."
    exit 1
  }
  $committedCheck = Invoke-Git -GitArgs @('diff', '--name-only', "$BaseRef...HEAD")
  if ($committedCheck.Count -gt 0) {
    $DiffArgs = @("$BaseRef...HEAD")
    $ModeLabel = "branch diff ($BaseRef...HEAD)"
  } else {
    $wtCheck = Invoke-Git -GitArgs @('diff', '--name-only', 'HEAD')
    if ($wtCheck.Count -gt 0) {
      $DiffArgs = @('HEAD')
      $ModeLabel = "working tree vs HEAD (no committed diff against $BaseRef)"
    } else {
      $DiffArgs = @("$BaseRef...HEAD")
      $ModeLabel = "branch diff ($BaseRef...HEAD)"
    }
  }
} else {
  $hasHead = Test-GitRef 'HEAD'
  $detectedBase = ''
  if ($hasHead) {
    foreach ($candidate in @('origin/main', 'main', 'origin/master', 'master')) {
      if (Test-GitRef $candidate) {
        $probe = Invoke-Git -GitArgs @('diff', '--name-only', "$candidate...HEAD")
        if ($probe.Count -gt 0) {
          $detectedBase = $candidate
          break
        }
      }
    }
  }
  if (-not [string]::IsNullOrWhiteSpace($detectedBase)) {
    $DiffArgs = @("$detectedBase...HEAD")
    $ModeLabel = "auto branch diff ($detectedBase...HEAD)"
  } elseif ($hasHead) {
    $DiffArgs = @('HEAD')
    $ModeLabel = 'working tree + staged vs HEAD'
  } else {
    $DiffArgs = @('--cached')
    $ModeLabel = 'initial commit staged (--cached)'
  }
}

$NameStatusLines = Invoke-Git -GitArgs (@('diff', '--name-status', '-M') + $DiffArgs)
$NumStatLines    = Invoke-Git -GitArgs (@('diff', '--numstat', '-M') + $DiffArgs)
$UnifiedLines    = Invoke-Git -GitArgs (@('diff', '--unified=0', '--no-color') + $DiffArgs)

$Lockfiles = @(
  'package-lock.json',
  'yarn.lock',
  'pnpm-lock.yaml',
  'pubspec.lock',
  'poetry.lock',
  'uv.lock',
  'go.sum',
  'Cargo.lock'
)

$DependencyManifests = @(
  'package.json',
  'pubspec.yaml',
  'pyproject.toml',
  'requirements.txt',
  'go.mod',
  'Cargo.toml'
)

function Get-BaseFileName {
  param([string]$RelPath)
  if ([string]::IsNullOrEmpty($RelPath)) { return '' }
  $normalized = $RelPath -replace '\\', '/'
  $parts = $normalized.Split('/')
  return $parts[$parts.Length - 1]
}

function Test-IsEnvFile {
  param([string]$RelPath)
  $base = Get-BaseFileName $RelPath
  if ($base -eq '.env') { return $true }
  if ($base -match '^\.env\..+$') {
    if ($base -imatch '^\.env\.(example|sample|template|dist)$') {
      return $false
    }
    return $true
  }
  return $false
}

function Test-IsMigrationPath {
  param([string]$RelPath)
  $normalized = ($RelPath -replace '\\', '/').ToLowerInvariant()
  return ($normalized -match '(^|/)migrations/' -or $normalized -match '(^|/)db/migrations/')
}

function Test-IsTestFile {
  param([string]$RelPath)
  $normalized = ($RelPath -replace '\\', '/').ToLowerInvariant()
  return ($normalized -match 'test' -or $normalized -match 'spec')
}

# Parse --name-status
$ChangedFiles = [System.Collections.Generic.List[hashtable]]::new()
$FileStatusMap = @{}

foreach ($line in $NameStatusLines) {
  if ([string]::IsNullOrWhiteSpace($line)) { continue }
  $parts = $line -split "`t"
  if ($parts.Count -lt 2) { continue }
  $status = $parts[0]
  $path1  = $parts[1]
  $path2  = if ($parts.Count -ge 3) { $parts[2] } else { $parts[1] }
  $ChangedFiles.Add(@{
    Status  = $status
    OldPath = $path1
    NewPath = $path2
  })
  $FileStatusMap[$path2] = $status
}

# Parse --numstat
$TotalAdded = 0
$TotalRemoved = 0
$LockfilesSkipped = 0
$NumStatByPath = @{}

foreach ($line in $NumStatLines) {
  if ([string]::IsNullOrWhiteSpace($line)) { continue }
  $parts = $line -split "`t"
  if ($parts.Count -lt 3) { continue }
  $addedStr = $parts[0]
  $removedStr = $parts[1]
  $filePath = $parts[$parts.Count - 1]

  $added = 0
  $removed = 0
  if ($addedStr -match '^\d+$') { $added = [int]$addedStr }
  if ($removedStr -match '^\d+$') { $removed = [int]$removedStr }

  $NumStatByPath[$filePath] = @{ Added = $added; Removed = $removed }

  $base = Get-BaseFileName $filePath
  $normPath = ($filePath -replace '\\', '/').TrimStart('./')
  $isExcluded = $false
  foreach ($prefix in $ExcludePaths) {
    if ($normPath -eq $prefix -or $normPath.StartsWith("$prefix/") -or $normPath.StartsWith($prefix)) {
      $isExcluded = $true
      break
    }
  }
  if (($Lockfiles -contains $base) -or $isExcluded) {
    $LockfilesSkipped++
  } else {
    $TotalAdded += $added
    $TotalRemoved += $removed
  }
}

$TotalDiffLines = $TotalAdded + $TotalRemoved

# Track results
$Results = [System.Collections.Generic.List[hashtable]]::new()
function Add-Result {
  param(
    [string]$Name,
    [ValidateSet('PASS', 'WARN', 'FAIL')]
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
}

# -----------------------------------------------------------------------------
# Check 1: PR Diff Size Budget
# -----------------------------------------------------------------------------
$WarnFloor = [Math]::Min(250, $MaxLines)
$lockNote = if ($LockfilesSkipped -gt 0) { " ($LockfilesSkipped lockfile(s) excluded)" } else { '' }

if ($TotalDiffLines -le $WarnFloor) {
  Add-Result -Name 'PR Diff Size Budget' -Status 'PASS' `
    -Summary "$TotalDiffLines lines (+$TotalAdded / -$TotalRemoved)$lockNote [<= $WarnFloor]"
} elseif ($TotalDiffLines -le $MaxLines) {
  Add-Result -Name 'PR Diff Size Budget' -Status 'WARN' `
    -Summary "$TotalDiffLines lines (+$TotalAdded / -$TotalRemoved)$lockNote [> $WarnFloor, <= $MaxLines] -- consider splitting into smaller slices"
} else {
  $sizeStatus = if ($Strict) { 'FAIL' } else { 'WARN' }
  $strictNote = if ($Strict) { ' (-Strict enabled)' } else { ' (pass -Strict to fail)' }
  Add-Result -Name 'PR Diff Size Budget' -Status $sizeStatus `
    -Summary "$TotalDiffLines lines (+$TotalAdded / -$TotalRemoved)$lockNote exceeds MaxLines=$MaxLines$strictNote"
}

# -----------------------------------------------------------------------------
# Check 2: Immutable Migrations Guard
# -----------------------------------------------------------------------------
$BadMigrations = [System.Collections.Generic.List[string]]::new()
$NewMigrations = [System.Collections.Generic.List[string]]::new()

foreach ($entry in $ChangedFiles) {
  $st = $entry.Status
  $isMigOld = Test-IsMigrationPath $entry.OldPath
  $isMigNew = Test-IsMigrationPath $entry.NewPath
  if (-not ($isMigOld -or $isMigNew)) { continue }

  if ($st -eq 'A' -or $st.StartsWith('C')) {
    $NewMigrations.Add($entry.NewPath)
  } else {
    $BadMigrations.Add("[$st] $($entry.OldPath)" + $(if ($entry.OldPath -ne $entry.NewPath) { " -> $($entry.NewPath)" } else { '' }))
  }
}

if ($BadMigrations.Count -gt 0) {
  Add-Result -Name 'Immutable Migrations' -Status 'FAIL' `
    -Summary "$($BadMigrations.Count) existing migration(s) modified, renamed, or deleted -- add a new forward migration instead" `
    -Details $BadMigrations.ToArray()
} elseif ($NewMigrations.Count -gt 0) {
  Add-Result -Name 'Immutable Migrations' -Status 'PASS' `
    -Summary "$($NewMigrations.Count) new migration file(s) added; zero existing migrations altered"
} else {
  Add-Result -Name 'Immutable Migrations' -Status 'PASS' `
    -Summary "No existing migration files altered"
}

# -----------------------------------------------------------------------------
# Check 3: Secrets & .env Guard
# -----------------------------------------------------------------------------
$SecretFindings = [System.Collections.Generic.List[string]]::new()
$TrackedFiles = Invoke-Git -GitArgs @('ls-files')

$FlaggedEnvFiles = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
foreach ($tf in $TrackedFiles) {
  if (Test-IsEnvFile $tf) {
    if ($FlaggedEnvFiles.Add($tf)) {
      $SecretFindings.Add("Tracked env file: $tf")
    }
  }
}
foreach ($entry in $ChangedFiles) {
  if ($entry.Status -ne 'D' -and (Test-IsEnvFile $entry.NewPath)) {
    if ($FlaggedEnvFiles.Add($entry.NewPath)) {
      $SecretFindings.Add("Changed/staged env file: $($entry.NewPath)")
    }
  }
}

$SecretPatterns = @(
  @{ Name = 'AWS Access Key';      Regex = 'AKIA[0-9A-Z]{16}' },
  @{ Name = 'Private Key Block';   Regex = '-----BEGIN (RSA |EC |OPENSSH )?PRIVATE KEY-----' },
  @{ Name = 'GitHub Token';        Regex = 'ghp_[A-Za-z0-9]{36}' },
  @{ Name = 'API Secret Key (sk-)'; Regex = 'sk-[A-Za-z0-9]{20,}' }
)
$PasswordRegex = '(?i)\bpassword\s*=\s*["'']([^"'']{8,})["'']'
$PlaceholderValueRegex = '(?i)(example|placeholder|changeme|change_me|your[_-]?pass|dummy|sample|fake|mock|test[_-]?pass|not[_-]?a[_-]?secret|xxxx|\*\*\*\*|\$\{|^<.*>$)'

# Also scan unified diff for Check 5 (Debug/Risky) and Check 6 (Test Hygiene)
$RiskyFindings = [System.Collections.Generic.List[string]]::new()
$AssertionRegex = '(?i)\b(assert|expect\s*\(|should|verify\s*\(|t\.(error|fatal)|fail\s*\()'
$TestAssertAdded = @{}
$TestAssertRemoved = @{}

$CurrentFile = ''
foreach ($line in $UnifiedLines) {
  if ($line.StartsWith('+++ b/')) {
    $CurrentFile = $line.Substring(6)
    continue
  }
  if ($line.StartsWith('+++ /dev/null')) {
    $CurrentFile = ''
    continue
  }
  if ($line.StartsWith('--- ') -or $line.StartsWith('@@ ') -or $line.StartsWith('diff --git ')) {
    continue
  }
  if ([string]::IsNullOrEmpty($CurrentFile)) { continue }

  $isAdded = $line.StartsWith('+')
  $isRemoved = $line.StartsWith('-')
  if (-not ($isAdded -or $isRemoved)) { continue }

  $content = $line.Substring(1)

  # Test assertion tracking for Check 6
  if (Test-IsTestFile $CurrentFile) {
    if ($content -match $AssertionRegex) {
      if ($isAdded) {
        if (-not $TestAssertAdded.ContainsKey($CurrentFile)) { $TestAssertAdded[$CurrentFile] = 0 }
        $TestAssertAdded[$CurrentFile]++
      } elseif ($isRemoved) {
        if (-not $TestAssertRemoved.ContainsKey($CurrentFile)) { $TestAssertRemoved[$CurrentFile] = 0 }
        $TestAssertRemoved[$CurrentFile]++
      }
    }
  }

  if (-not $isAdded) { continue }

  # Check 3: Secret patterns on added lines (never print the secret value)
  foreach ($sp in $SecretPatterns) {
    if ($content -cmatch $sp.Regex) {
      $SecretFindings.Add("$($CurrentFile): matched $($sp.Name)")
    }
  }
  $pwMatches = [regex]::Matches($content, $PasswordRegex)
  foreach ($m in $pwMatches) {
    $pwVal = $m.Groups[1].Value
    if ($pwVal -notmatch $PlaceholderValueRegex) {
      $SecretFindings.Add("$($CurrentFile): hardcoded password literal")
    }
  }

  # Check 5: Debug / Risky patterns on added lines (skip prose documentation files)
  if ($CurrentFile -notmatch '(?i)\.(md|mdx|txt|rst)$') {
    if ($content -match 'console\.log\(') {
      $RiskyFindings.Add("$($CurrentFile): console.log(")
    }
    if ($content -match '(^|[^A-Za-z0-9_])debugger([^A-Za-z0-9_]|$)') {
      $RiskyFindings.Add("$($CurrentFile): debugger statement")
    }
    if ($content -match 'dangerouslySetInnerHTML') {
      $RiskyFindings.Add("$($CurrentFile): dangerouslySetInnerHTML")
    }
    if ($content -match 'innerHTML\s*=') {
      $RiskyFindings.Add("$($CurrentFile): innerHTML assignment")
    }
    if ($content -match '(^|[^A-Za-z0-9_])eval\(') {
      $RiskyFindings.Add("$($CurrentFile): eval(")
    }
    if ($content -match 'catch\s*(\([^)]*\))?\s*\{\s*\}') {
      $RiskyFindings.Add("$($CurrentFile): empty catch block")
    }
    if ($CurrentFile -imatch '\.(ts|tsx)$' -and $content -match ':\s*any\b') {
      $RiskyFindings.Add("$($CurrentFile): TypeScript ': any'")
    }
    if ($CurrentFile -imatch '\.(ts|tsx)$' -and $content -match '\bas\s+any\b') {
      $RiskyFindings.Add("$($CurrentFile): TypeScript 'as any'")
    }
    if ($content -match '@ts-(ignore|nocheck)\b') {
      $RiskyFindings.Add("$($CurrentFile): @ts-ignore/@ts-nocheck suppression")
    }
    if ($content -match '\beslint-disable\b') {
      $RiskyFindings.Add("$($CurrentFile): eslint-disable suppression")
    }
    if ($CurrentFile -imatch '\.dart$' -and $content -match '//\s*ignore(_for_file)?:') {
      $RiskyFindings.Add("$($CurrentFile): Dart // ignore suppression")
    }
    if ($CurrentFile -imatch '\.py$' -and $content -match '#\s*(type:\s*ignore|noqa)\b') {
      $RiskyFindings.Add("$($CurrentFile): Python # type: ignore / # noqa suppression")
    }
    if ($content -match '\b(TODO|FIXME)\b' -and $content -notmatch '\b(TODO|FIXME)\s*\(\s*(#[0-9]+|[A-Z][A-Z0-9]+-[0-9]+)\s*\)') {
      $RiskyFindings.Add("$($CurrentFile): orphan TODO/FIXME without issue ID")
    }
    if ($content -match '^(\t{4,}| {16,})\S') {
      $RiskyFindings.Add("$($CurrentFile): deep nesting (>= 4 levels)")
    }
  }
}

if ($SecretFindings.Count -gt 0) {
  $uniqueSecrets = @($SecretFindings | Select-Object -Unique)
  Add-Result -Name 'Secrets & .env Guard' -Status 'FAIL' `
    -Summary "$($uniqueSecrets.Count) potential secret or .env exposure(s) detected (values redacted)" `
    -Details $uniqueSecrets
} else {
  Add-Result -Name 'Secrets & .env Guard' -Status 'PASS' `
    -Summary "No tracked .env files or obvious secret patterns detected"
}

# -----------------------------------------------------------------------------
# Check 4: Dependency Manifest Audit
# -----------------------------------------------------------------------------
$ChangedManifests = [System.Collections.Generic.List[string]]::new()
foreach ($entry in $ChangedFiles) {
  $base = Get-BaseFileName $entry.NewPath
  if ($DependencyManifests -contains $base) {
    $ChangedManifests.Add("[$($entry.Status)] $($entry.NewPath)")
  }
}

if ($ChangedManifests.Count -gt 0) {
  Add-Result -Name 'Dependency Manifests' -Status 'WARN' `
    -Summary "$($ChangedManifests.Count) dependency manifest(s) changed -- verify necessity, license, and CVEs" `
    -Details $ChangedManifests.ToArray()
} else {
  Add-Result -Name 'Dependency Manifests' -Status 'PASS' `
    -Summary "No dependency manifests modified"
}

# -----------------------------------------------------------------------------
# Check 5: Debug / Risky Patterns Scan
# -----------------------------------------------------------------------------
if ($RiskyFindings.Count -gt 0) {
  $uniqueRisky = @($RiskyFindings | Select-Object -Unique)
  $shown = if ($uniqueRisky.Count -gt 15) {
    @($uniqueRisky[0..14]) + @("... and $($uniqueRisky.Count - 15) more")
  } else {
    $uniqueRisky
  }
  Add-Result -Name 'Debug / Risky Patterns' -Status 'WARN' `
    -Summary "$($RiskyFindings.Count) risky/debug pattern occurrence(s) in added lines" `
    -Details $shown
} else {
  Add-Result -Name 'Debug / Risky Patterns' -Status 'PASS' `
    -Summary "No debug or risky patterns detected in added lines"
}

# -----------------------------------------------------------------------------
# Check 6: Test Hygiene Check
# -----------------------------------------------------------------------------
$WeakenedTests = [System.Collections.Generic.List[string]]::new()
foreach ($entry in $ChangedFiles) {
  $st = $entry.Status
  if ($st -eq 'A') { continue } # New test file is good
  $targetPath = if ($st -eq 'D') { $entry.OldPath } else { $entry.NewPath }
  if (-not (Test-IsTestFile $targetPath)) { continue }

  if ($st -eq 'D') {
    $WeakenedTests.Add("[D] $targetPath (entire test file deleted)")
    continue
  }

  $stat = $NumStatByPath[$targetPath]
  $addedLines = if ($null -ne $stat) { $stat.Added } else { 0 }
  $removedLines = if ($null -ne $stat) { $stat.Removed } else { 0 }
  $aAdded = if ($TestAssertAdded.ContainsKey($targetPath)) { $TestAssertAdded[$targetPath] } else { 0 }
  $aRemoved = if ($TestAssertRemoved.ContainsKey($targetPath)) { $TestAssertRemoved[$targetPath] } else { 0 }

  if (($removedLines -gt 0 -and $removedLines -gt $addedLines) -or ($aRemoved -gt 0 -and $aRemoved -gt $aAdded)) {
    $WeakenedTests.Add("[$st] $targetPath (+$addedLines/-$removedLines lines, +$aAdded/-$aRemoved assertions)")
  }
}

if ($WeakenedTests.Count -gt 0) {
  Add-Result -Name 'Test Hygiene' -Status 'WARN' `
    -Summary "$($WeakenedTests.Count) existing test file(s) lost lines/assertions without offsetting additions -- verify tests were not weakened" `
    -Details $WeakenedTests.ToArray()
} else {
  Add-Result -Name 'Test Hygiene' -Status 'PASS' `
    -Summary "No existing test files weakened"
}

# -----------------------------------------------------------------------------
# Check 7: Optional Auto-Detected Stack Linters / Typecheckers (-RunLinters)
# -----------------------------------------------------------------------------
if ($RunLinters) {
  $LinterFailures = [System.Collections.Generic.List[string]]::new()
  $LinterWarnings = [System.Collections.Generic.List[string]]::new()
  $LinterPassed   = [System.Collections.Generic.List[string]]::new()

  function Invoke-StackTool {
    param([string]$Label, [string]$Exe, [string[]]$ToolArgs)
    $prevPref = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
      Push-Location $RepoDir
      try {
        $out = & $Exe @ToolArgs 2>&1
        $ec = $LASTEXITCODE
      } finally {
        Pop-Location
      }
    } finally {
      $ErrorActionPreference = $prevPref
    }
    if ($ec -eq 0) {
      $LinterPassed.Add($Label)
    } else {
      $snippet = (($out | Select-Object -First 3) -join ' | ').Trim()
      if ([string]::IsNullOrWhiteSpace($snippet)) { $snippet = "exit $ec" }
      $LinterFailures.Add("$Label failed: $snippet")
    }
  }

  $hasTs = Test-Path -LiteralPath (Join-Path $RepoDir 'tsconfig.json') -PathType Leaf
  if ($hasTs) {
    $localTsc = Join-Path $RepoDir 'node_modules\.bin\tsc.cmd'
    if (-not (Test-Path -LiteralPath $localTsc -PathType Leaf)) {
      $localTsc = Join-Path $RepoDir 'node_modules\.bin\tsc'
    }
    if (Test-Path -LiteralPath $localTsc -PathType Leaf) {
      Invoke-StackTool -Label 'tsc --noEmit' -Exe $localTsc -ToolArgs @('--noEmit')
    } else {
      $LinterWarnings.Add('tsconfig.json detected but local node_modules/.bin/tsc not installed (skipped)')
    }
  }

  $hasDart = Test-Path -LiteralPath (Join-Path $RepoDir 'pubspec.yaml') -PathType Leaf
  if ($hasDart) {
    $dartCmd = Get-Command dart -ErrorAction SilentlyContinue
    if ($dartCmd) {
      Invoke-StackTool -Label 'dart analyze' -Exe $dartCmd.Source -ToolArgs @('analyze')
    } else {
      $LinterWarnings.Add('pubspec.yaml detected but dart not found on PATH (skipped)')
    }
  }

  $hasPy = (Test-Path -LiteralPath (Join-Path $RepoDir 'pyproject.toml') -PathType Leaf) -or (Test-Path -LiteralPath (Join-Path $RepoDir 'requirements.txt') -PathType Leaf)
  if ($hasPy) {
    $ruffCmd = Get-Command ruff -ErrorAction SilentlyContinue
    if ($ruffCmd) {
      Invoke-StackTool -Label 'ruff check .' -Exe $ruffCmd.Source -ToolArgs @('check', '.')
    } else {
      $LinterWarnings.Add('Python manifest detected but ruff not found on PATH (skipped)')
    }
  }

  $hasGo = Test-Path -LiteralPath (Join-Path $RepoDir 'go.mod') -PathType Leaf
  if ($hasGo) {
    $goCmd = Get-Command go -ErrorAction SilentlyContinue
    if ($goCmd) {
      Invoke-StackTool -Label 'go vet ./...' -Exe $goCmd.Source -ToolArgs @('vet', './...')
    } else {
      $LinterWarnings.Add('go.mod detected but go not found on PATH (skipped)')
    }
  }

  if ($LinterFailures.Count -gt 0) {
    Add-Result -Name 'Stack Linters' -Status 'FAIL' `
      -Summary "$($LinterFailures.Count) stack linter(s) failed" `
      -Details ($LinterFailures.ToArray() + $LinterWarnings.ToArray())
  } elseif ($LinterWarnings.Count -gt 0 -and $LinterPassed.Count -eq 0) {
    Add-Result -Name 'Stack Linters' -Status 'WARN' `
      -Summary "Detected stack tool(s) unavailable on PATH" `
      -Details $LinterWarnings.ToArray()
  } elseif ($LinterPassed.Count -gt 0) {
    Add-Result -Name 'Stack Linters' -Status 'PASS' `
      -Summary ("Passed: " + ($LinterPassed -join ', ')) `
      -Details $LinterWarnings.ToArray()
  } else {
    Add-Result -Name 'Stack Linters' -Status 'PASS' `
      -Summary "No supported language manifest detected (skipped)"
  }
}

# -----------------------------------------------------------------------------
# Render Report
# -----------------------------------------------------------------------------
Write-Host ""
Write-Host "=== Clean Vibe Coding -- PR Health Check ==="
if (-not [string]::IsNullOrWhiteSpace($ConfigLabel)) {
  Write-Host "Config   : $ConfigLabel"
}
Write-Host "Mode     : $ModeLabel"
Write-Host "Files    : $($ChangedFiles.Count) changed (+$TotalAdded / -$TotalRemoved lines, excluding lockfiles)"
Write-Host ""

$PassCount = 0
$WarnCount = 0
$FailCount = 0

foreach ($r in $Results) {
  switch ($r.Status) {
    'PASS' { $PassCount++ }
    'WARN' { $WarnCount++ }
    'FAIL' { $FailCount++ }
  }
  $tag = "[$($r.Status)]"
  $paddedName = $r.Name.PadRight(24)
  Write-Host "$tag $paddedName : $($r.Summary)"
  foreach ($d in $r.Details) {
    Write-Host "       - $d"
  }
}

Write-Host ""
Write-Host "Summary  : $PassCount PASS, $WarnCount WARN, $FailCount FAIL"

if ($FailCount -gt 0) {
  Write-Host "Result   : FAIL (exit 1)"
  exit 1
} elseif ($WarnCount -gt 0) {
  Write-Host "Result   : PASS WITH WARNINGS (exit 0)"
  exit 0
} else {
  Write-Host "Result   : PASS (exit 0)"
  exit 0
}
