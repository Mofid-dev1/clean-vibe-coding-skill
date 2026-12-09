#!/usr/bin/env bash
set -euo pipefail

# Zero-dependency local and CI PR quality-gate script for Clean Vibe Coding.
# Inspects a Git diff and runs six automated health checks:
#   1. PR Diff Size Budget (excluding lockfiles)
#   2. Immutable Migrations Guard
#   3. Secrets & .env Guard
#   4. Dependency Manifest Audit
#   5. Debug / Risky Patterns Scan
#   6. Test Hygiene Check
#
# Usage:
#   ./pr-health-check.sh [--base REF] [--staged] [--max-lines N] [--strict] [--repo-dir DIR]

BASE_REF=""
STAGED=0
MAX_LINES=400
MAX_LINES_SET=0
STRICT=0
STRICT_SET=0
RUN_LINTERS=0
RUN_LINTERS_SET=0
REPO_DIR="$(pwd)"
CONFIG_LABEL=""
EXCLUDE_PATHS=()

usage() {
  cat <<'EOF'
Usage: pr-health-check.sh [OPTIONS]

Options:
  --base, -b REF       Compare against base Git ref (e.g. main, origin/main)
  --staged             Inspect only staged changes (git diff --cached)
  --max-lines N        Diff size budget ceiling (default: 400)
  --strict             Exit 1 (FAIL) if diff exceeds --max-lines
  --run-linters        Auto-detect and run installed stack linters/typecheckers
  --repo-dir DIR       Target Git repository directory (default: current dir)
  --help, -h           Show this help message
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --base|-b)
      [[ $# -ge 2 ]] || { echo "Error: --base requires an argument" >&2; exit 1; }
      BASE_REF="$2"; shift 2 ;;
    --staged)
      STAGED=1; shift ;;
    --max-lines)
      [[ $# -ge 2 ]] || { echo "Error: --max-lines requires an argument" >&2; exit 1; }
      MAX_LINES="$2"; MAX_LINES_SET=1; shift 2 ;;
    --strict)
      STRICT=1; STRICT_SET=1; shift ;;
    --run-linters)
      RUN_LINTERS=1; RUN_LINTERS_SET=1; shift ;;
    --repo-dir)
      [[ $# -ge 2 ]] || { echo "Error: --repo-dir requires an argument" >&2; exit 1; }
      REPO_DIR="$2"; shift 2 ;;
    --help|-h)
      usage; exit 0 ;;
    *)
      echo "Error: Unknown option: $1" >&2
      usage >&2
      exit 1 ;;
  esac
done

# Optional .cvcrc.json config auto-loading (zero jq dependency; CLI flags override)
CVC_CONFIG="${REPO_DIR}/.cvcrc.json"
if [[ -f "${CVC_CONFIG}" ]]; then
  cfg_flat="$(tr '\r\n' '  ' < "${CVC_CONFIG}")"
  cfg_mode="$(printf '%s' "${cfg_flat}" | grep -Eo '"mode"[[:space:]]*:[[:space:]]*"[^"]*"' | head -n1 | sed -E 's/.*"([^"]*)"$/\1/' | tr '[:upper:]' '[:lower:]' || true)"
  [[ -n "${cfg_mode}" ]] || cfg_mode="solo"

  if [[ "${MAX_LINES_SET}" -eq 0 ]]; then
    cfg_max="$(printf '%s' "${cfg_flat}" | grep -Eo '"maxPrLines"[[:space:]]*:[[:space:]]*[0-9]+' | head -n1 | sed -E 's/.*:[[:space:]]*([0-9]+)$/\1/' || true)"
    if [[ "${cfg_max}" =~ ^[0-9]+$ ]] && [[ "${cfg_max}" -ge 1 ]]; then
      MAX_LINES="${cfg_max}"
    fi
  fi

  if [[ "${STRICT_SET}" -eq 0 ]]; then
    cfg_strict="$(printf '%s' "${cfg_flat}" | grep -Eo '"strict"[[:space:]]*:[[:space:]]*(true|false)' | head -n1 | sed -E 's/.*:[[:space:]]*(true|false)$/\1/' || true)"
    if [[ "${cfg_strict}" == "true" || "${cfg_mode}" == "enterprise" ]]; then
      STRICT=1
    fi
  fi

  if [[ "${RUN_LINTERS_SET}" -eq 0 ]]; then
    cfg_linters="$(printf '%s' "${cfg_flat}" | grep -Eo '"runLinters"[[:space:]]*:[[:space:]]*(true|false)' | head -n1 | sed -E 's/.*:[[:space:]]*(true|false)$/\1/' || true)"
    if [[ "${cfg_linters}" == "true" ]]; then
      RUN_LINTERS=1
    fi
  fi

  cfg_excl_block="$(printf '%s' "${cfg_flat}" | grep -Eo '"excludePaths"[[:space:]]*:[[:space:]]*\[[^]]*\]' | head -n1 || true)"
  if [[ -n "${cfg_excl_block}" ]]; then
    while IFS= read -r ex_item; do
      ex_clean="${ex_item#\"}"
      ex_clean="${ex_clean%\"}"
      ex_clean="${ex_clean#./}"
      [[ -n "${ex_clean}" && "${ex_clean}" != "excludePaths" ]] && EXCLUDE_PATHS+=("${ex_clean}")
    done < <(printf '%s' "${cfg_excl_block}" | sed -E 's/^"excludePaths"[[:space:]]*:[[:space:]]*//' | grep -Eo '"[^"]+"' || true)
  fi

  CONFIG_LABEL=".cvcrc.json (mode=${cfg_mode})"
fi

if ! [[ "${MAX_LINES}" =~ ^[0-9]+$ ]] || [[ "${MAX_LINES}" -lt 1 ]]; then
  echo "Error: --max-lines must be a positive integer." >&2
  exit 1
fi

if ! command -v git >/dev/null 2>&1; then
  echo "Error: git is required but was not found on PATH." >&2
  exit 1
fi

if ! git -C "${REPO_DIR}" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  echo "Error: Not a Git repository: ${REPO_DIR}" >&2
  exit 1
fi

git_ref_exists() {
  git -C "${REPO_DIR}" rev-parse --verify --quiet "$1" >/dev/null 2>&1
}

git_cmd() {
  git -C "${REPO_DIR}" -c core.quotepath=false "$@"
}

# Determine diff range/mode
DIFF_ARGS=()
MODE_LABEL=""

if [[ "${STAGED}" -eq 1 ]]; then
  DIFF_ARGS=(--cached)
  MODE_LABEL="staged (--cached)"
elif [[ -n "${BASE_REF}" ]]; then
  if ! git_ref_exists "${BASE_REF}"; then
    echo "Error: Base ref '${BASE_REF}' not found. Fetch it first (e.g. git fetch origin) or pass a valid ref." >&2
    exit 1
  fi
  if [[ -n "$(git_cmd diff --name-only "${BASE_REF}...HEAD")" ]]; then
    DIFF_ARGS=("${BASE_REF}...HEAD")
    MODE_LABEL="branch diff (${BASE_REF}...HEAD)"
  elif [[ -n "$(git_cmd diff --name-only HEAD)" ]]; then
    DIFF_ARGS=(HEAD)
    MODE_LABEL="working tree vs HEAD (no committed diff against ${BASE_REF})"
  else
    DIFF_ARGS=("${BASE_REF}...HEAD")
    MODE_LABEL="branch diff (${BASE_REF}...HEAD)"
  fi
else
  HAS_HEAD=0
  if git_ref_exists HEAD; then
    HAS_HEAD=1
  fi
  DETECTED_BASE=""
  if [[ "${HAS_HEAD}" -eq 1 ]]; then
    for candidate in origin/main main origin/master master; do
      if git_ref_exists "${candidate}"; then
        if [[ -n "$(git_cmd diff --name-only "${candidate}...HEAD")" ]]; then
          DETECTED_BASE="${candidate}"
          break
        fi
      fi
    done
  fi
  if [[ -n "${DETECTED_BASE}" ]]; then
    DIFF_ARGS=("${DETECTED_BASE}...HEAD")
    MODE_LABEL="auto branch diff (${DETECTED_BASE}...HEAD)"
  elif [[ "${HAS_HEAD}" -eq 1 ]]; then
    DIFF_ARGS=(HEAD)
    MODE_LABEL="working tree + staged vs HEAD"
  else
    DIFF_ARGS=(--cached)
    MODE_LABEL="initial commit staged (--cached)"
  fi
fi

WORK_DIR="$(mktemp -d)"
trap 'rm -rf "${WORK_DIR}"' EXIT

git_cmd diff --name-status -M "${DIFF_ARGS[@]}" > "${WORK_DIR}/name_status.txt"
git_cmd diff --numstat -M "${DIFF_ARGS[@]}" > "${WORK_DIR}/numstat.txt"
git_cmd diff --unified=0 --no-color "${DIFF_ARGS[@]}" > "${WORK_DIR}/unified.txt"
git_cmd ls-files > "${WORK_DIR}/tracked.txt"

TAB=$'\t'

is_lockfile() {
  local base="${1##*/}"
  case "${base}" in
    package-lock.json|yarn.lock|pnpm-lock.yaml|pubspec.lock|poetry.lock|uv.lock|go.sum|Cargo.lock)
      return 0 ;;
    *)
      return 1 ;;
  esac
}

is_manifest() {
  local base="${1##*/}"
  case "${base}" in
    package.json|pubspec.yaml|pyproject.toml|requirements.txt|go.mod|Cargo.toml)
      return 0 ;;
    *)
      return 1 ;;
  esac
}

is_env_file() {
  local base="${1##*/}"
  local lower
  lower="$(printf '%s' "${base}" | tr '[:upper:]' '[:lower:]')"
  if [[ "${lower}" == ".env" ]]; then
    return 0
  fi
  if [[ "${lower}" == .env.* ]]; then
    case "${lower}" in
      .env.example|.env.sample|.env.template|.env.dist) return 1 ;;
      *) return 0 ;;
    esac
  fi
  return 1
}

is_migration_path() {
  local lower
  lower="$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]')"
  case "${lower}" in
    migrations/*|*/migrations/*|db/migrations/*|*/db/migrations/*)
      return 0 ;;
    *)
      return 1 ;;
  esac
}

is_test_file() {
  local lower
  lower="$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]')"
  case "${lower}" in
    *test*|*spec*) return 0 ;;
    *) return 1 ;;
  esac
}

# Extract added and removed lines as "<file>\t<content>" using portable awk
awk -v added_out="${WORK_DIR}/added.tsv" -v removed_out="${WORK_DIR}/removed.tsv" '
BEGIN { cur = "" }
/^\+\+\+ b\// { cur = substr($0, 7); next }
/^\+\+\+ \/dev\/null/ { cur = ""; next }
/^--- / || /^@@ / || /^diff --git / { next }
cur != "" && substr($0, 1, 1) == "+" {
  print cur "\t" substr($0, 2) > added_out
  next
}
cur != "" && substr($0, 1, 1) == "-" {
  print cur "\t" substr($0, 2) > removed_out
  next
}
' "${WORK_DIR}/unified.txt"
touch "${WORK_DIR}/added.tsv" "${WORK_DIR}/removed.tsv"

# Count changed files and diff lines (excluding lockfiles)
CHANGED_FILE_COUNT=0
while IFS= read -r line; do
  [[ -n "${line}" ]] || continue
  CHANGED_FILE_COUNT=$((CHANGED_FILE_COUNT + 1))
done < "${WORK_DIR}/name_status.txt"

TOTAL_ADDED=0
TOTAL_REMOVED=0
LOCKFILES_SKIPPED=0

while IFS="${TAB}" read -r added_str removed_str path_col rest_col; do
  [[ -n "${added_str}" ]] || continue
  file_path="${path_col}"
  if [[ -n "${rest_col:-}" ]]; then
    file_path="${rest_col}"
  fi
  a=0
  r=0
  if [[ "${added_str}" =~ ^[0-9]+$ ]]; then a="${added_str}"; fi
  if [[ "${removed_str}" =~ ^[0-9]+$ ]]; then r="${removed_str}"; fi

  is_excluded=0
  norm_fp="${file_path#./}"
  if [[ ${#EXCLUDE_PATHS[@]} -gt 0 ]]; then
    for ex_prefix in "${EXCLUDE_PATHS[@]}"; do
      case "${norm_fp}" in
        "${ex_prefix}"|"${ex_prefix}/"*|"${ex_prefix}"*) is_excluded=1; break ;;
      esac
    done
  fi

  if is_lockfile "${file_path}" || [[ "${is_excluded}" -eq 1 ]]; then
    LOCKFILES_SKIPPED=$((LOCKFILES_SKIPPED + 1))
  else
    TOTAL_ADDED=$((TOTAL_ADDED + a))
    TOTAL_REMOVED=$((TOTAL_REMOVED + r))
  fi
done < "${WORK_DIR}/numstat.txt"

TOTAL_DIFF_LINES=$((TOTAL_ADDED + TOTAL_REMOVED))

PASS_COUNT=0
WARN_COUNT=0
FAIL_COUNT=0
REPORT_FILE="${WORK_DIR}/report.txt"
: > "${REPORT_FILE}"

record_check() {
  local name="$1"
  local status="$2"
  local summary="$3"
  local details_file="${4:-}"

  case "${status}" in
    PASS) PASS_COUNT=$((PASS_COUNT + 1)) ;;
    WARN) WARN_COUNT=$((WARN_COUNT + 1)) ;;
    FAIL) FAIL_COUNT=$((FAIL_COUNT + 1)) ;;
  esac

  printf '[%s] %-24s : %s\n' "${status}" "${name}" "${summary}" >> "${REPORT_FILE}"
  if [[ -n "${details_file}" && -s "${details_file}" ]]; then
    while IFS= read -r d; do
      [[ -n "${d}" ]] || continue
      printf '       - %s\n' "${d}" >> "${REPORT_FILE}"
    done < "${details_file}"
  fi
}

# -----------------------------------------------------------------------------
# Check 1: PR Diff Size Budget
# -----------------------------------------------------------------------------
WARN_FLOOR=250
if [[ "${MAX_LINES}" -lt "${WARN_FLOOR}" ]]; then
  WARN_FLOOR="${MAX_LINES}"
fi

LOCK_NOTE=""
if [[ "${LOCKFILES_SKIPPED}" -gt 0 ]]; then
  LOCK_NOTE=" (${LOCKFILES_SKIPPED} lockfile(s) excluded)"
fi

if [[ "${TOTAL_DIFF_LINES}" -le "${WARN_FLOOR}" ]]; then
  record_check "PR Diff Size Budget" "PASS" \
    "${TOTAL_DIFF_LINES} lines (+${TOTAL_ADDED} / -${TOTAL_REMOVED})${LOCK_NOTE} [<= ${WARN_FLOOR}]"
elif [[ "${TOTAL_DIFF_LINES}" -le "${MAX_LINES}" ]]; then
  record_check "PR Diff Size Budget" "WARN" \
    "${TOTAL_DIFF_LINES} lines (+${TOTAL_ADDED} / -${TOTAL_REMOVED})${LOCK_NOTE} [> ${WARN_FLOOR}, <= ${MAX_LINES}] -- consider splitting into smaller slices"
else
  if [[ "${STRICT}" -eq 1 ]]; then
    record_check "PR Diff Size Budget" "FAIL" \
      "${TOTAL_DIFF_LINES} lines (+${TOTAL_ADDED} / -${TOTAL_REMOVED})${LOCK_NOTE} exceeds --max-lines=${MAX_LINES} (--strict enabled)"
  else
    record_check "PR Diff Size Budget" "WARN" \
      "${TOTAL_DIFF_LINES} lines (+${TOTAL_ADDED} / -${TOTAL_REMOVED})${LOCK_NOTE} exceeds --max-lines=${MAX_LINES} (pass --strict to fail)"
  fi
fi

# -----------------------------------------------------------------------------
# Check 2: Immutable Migrations Guard
# -----------------------------------------------------------------------------
BAD_MIGRATIONS="${WORK_DIR}/bad_migrations.txt"
: > "${BAD_MIGRATIONS}"
NEW_MIG_COUNT=0

while IFS="${TAB}" read -r st p1 p2; do
  [[ -n "${st}" ]] || continue
  old_path="${p1}"
  new_path="${p2:-$p1}"
  if is_migration_path "${old_path}" || is_migration_path "${new_path}"; then
    case "${st}" in
      A|C*)
        NEW_MIG_COUNT=$((NEW_MIG_COUNT + 1)) ;;
      *)
        if [[ "${old_path}" != "${new_path}" ]]; then
          printf '[%s] %s -> %s\n' "${st}" "${old_path}" "${new_path}" >> "${BAD_MIGRATIONS}"
        else
          printf '[%s] %s\n' "${st}" "${old_path}" >> "${BAD_MIGRATIONS}"
        fi ;;
    esac
  fi
done < "${WORK_DIR}/name_status.txt"

if [[ -s "${BAD_MIGRATIONS}" ]]; then
  bad_mig_count="$(wc -l < "${BAD_MIGRATIONS}" | tr -d ' ')"
  record_check "Immutable Migrations" "FAIL" \
    "${bad_mig_count} existing migration(s) modified, renamed, or deleted -- add a new forward migration instead" \
    "${BAD_MIGRATIONS}"
elif [[ "${NEW_MIG_COUNT}" -gt 0 ]]; then
  record_check "Immutable Migrations" "PASS" \
    "${NEW_MIG_COUNT} new migration file(s) added; zero existing migrations altered"
else
  record_check "Immutable Migrations" "PASS" \
    "No existing migration files altered"
fi

# -----------------------------------------------------------------------------
# Check 3: Secrets & .env Guard
# -----------------------------------------------------------------------------
SECRET_FINDINGS="${WORK_DIR}/secrets_raw.txt"
: > "${SECRET_FINDINGS}"

ENV_FILES_RAW="${WORK_DIR}/env_files_raw.txt"
: > "${ENV_FILES_RAW}"

while IFS= read -r tf; do
  [[ -n "${tf}" ]] || continue
  if is_env_file "${tf}"; then
    printf '%s\n' "${tf}" >> "${ENV_FILES_RAW}"
  fi
done < "${WORK_DIR}/tracked.txt"

while IFS="${TAB}" read -r st p1 p2; do
  [[ -n "${st}" ]] || continue
  [[ "${st}" != "D" ]] || continue
  new_path="${p2:-$p1}"
  if is_env_file "${new_path}"; then
    printf '%s\n' "${new_path}" >> "${ENV_FILES_RAW}"
  fi
done < "${WORK_DIR}/name_status.txt"

sort -u "${ENV_FILES_RAW}" | while IFS= read -r ef; do
  [[ -n "${ef}" ]] || continue
  printf 'Tracked/staged env file: %s\n' "${ef}" >> "${SECRET_FINDINGS}"
done

scan_secret_pattern() {
  local label="$1"
  local pattern="$2"
  local matches
  matches="$(grep -E "^[^${TAB}]*${TAB}.*${pattern}" "${WORK_DIR}/added.tsv" 2>/dev/null || true)"
  if [[ -n "${matches}" ]]; then
    printf '%s\n' "${matches}" | cut -f1 | sort -u | while IFS= read -r f; do
      [[ -n "${f}" ]] || continue
      printf '%s: matched %s\n' "${f}" "${label}" >> "${SECRET_FINDINGS}"
    done
  fi
}

scan_secret_pattern "AWS Access Key" 'AKIA[0-9A-Z]{16}'
scan_secret_pattern "Private Key Block" '-----BEGIN (RSA |EC |OPENSSH )?PRIVATE KEY-----'
scan_secret_pattern "GitHub Token" 'ghp_[A-Za-z0-9]{36}'
scan_secret_pattern "API Secret Key (sk-)" 'sk-[A-Za-z0-9]{20,}'

# Hardcoded password literal check (excluding common test/example placeholders)
PW_MATCHES="$(grep -iE "^[^${TAB}]*${TAB}.*(${TAB}|[^[:alnum:]_])password[[:space:]]*=[[:space:]]*[\"'][^\"']{8,}[\"']" "${WORK_DIR}/added.tsv" 2>/dev/null || true)"
if [[ -n "${PW_MATCHES}" ]]; then
  printf '%s\n' "${PW_MATCHES}" | while IFS="${TAB}" read -r f content; do
    [[ -n "${f}" ]] || continue
    if ! printf '%s' "${content}" | grep -iE "(example|placeholder|changeme|change_me|your[_-]?pass|dummy|sample|fake|mock|test[_-]?pass|not[_-]?a[_-]?secret|xxxx|\*\*\*\*|\$\{|<[^>]+>)" >/dev/null 2>&1; then
      printf '%s: hardcoded password literal\n' "${f}" >> "${SECRET_FINDINGS}"
    fi
  done
fi

SECRET_UNIQUE="${WORK_DIR}/secrets_unique.txt"
sort -u "${SECRET_FINDINGS}" > "${SECRET_UNIQUE}"

if [[ -s "${SECRET_UNIQUE}" ]]; then
  sec_count="$(wc -l < "${SECRET_UNIQUE}" | tr -d ' ')"
  record_check "Secrets & .env Guard" "FAIL" \
    "${sec_count} potential secret or .env exposure(s) detected (values redacted)" \
    "${SECRET_UNIQUE}"
else
  record_check "Secrets & .env Guard" "PASS" \
    "No tracked .env files or obvious secret patterns detected"
fi

# -----------------------------------------------------------------------------
# Check 4: Dependency Manifest Audit
# -----------------------------------------------------------------------------
MANIFEST_FINDINGS="${WORK_DIR}/manifests.txt"
: > "${MANIFEST_FINDINGS}"

while IFS="${TAB}" read -r st p1 p2; do
  [[ -n "${st}" ]] || continue
  new_path="${p2:-$p1}"
  if is_manifest "${new_path}"; then
    printf '[%s] %s\n' "${st}" "${new_path}" >> "${MANIFEST_FINDINGS}"
  fi
done < "${WORK_DIR}/name_status.txt"

if [[ -s "${MANIFEST_FINDINGS}" ]]; then
  man_count="$(wc -l < "${MANIFEST_FINDINGS}" | tr -d ' ')"
  record_check "Dependency Manifests" "WARN" \
    "${man_count} dependency manifest(s) changed -- verify necessity, license, and CVEs" \
    "${MANIFEST_FINDINGS}"
else
  record_check "Dependency Manifests" "PASS" \
    "No dependency manifests modified"
fi

# -----------------------------------------------------------------------------
# Check 5: Debug / Risky Patterns Scan
# -----------------------------------------------------------------------------
RISKY_RAW="${WORK_DIR}/risky_raw.txt"
: > "${RISKY_RAW}"

scan_risky_pattern() {
  local label="$1"
  local pattern="$2"
  local source_file="$3"
  local matches
  matches="$(grep -E "${pattern}" "${source_file}" 2>/dev/null || true)"
  if [[ -n "${matches}" ]]; then
    printf '%s\n' "${matches}" | cut -f1 | while IFS= read -r f; do
      [[ -n "${f}" ]] || continue
      printf '%s: %s\n' "${f}" "${label}" >> "${RISKY_RAW}"
    done
  fi
}

# Exclude prose documentation files from code debug/risky pattern warnings
grep -viE "\.(md|mdx|txt|rst)${TAB}" "${WORK_DIR}/added.tsv" > "${WORK_DIR}/added_code.tsv" 2>/dev/null || true

scan_risky_pattern "console.log(" "^[^${TAB}]*${TAB}.*console\.log\(" "${WORK_DIR}/added_code.tsv"
scan_risky_pattern "debugger statement" "^[^${TAB}]*${TAB}.*(${TAB}|[^[:alnum:]_])debugger([^[:alnum:]_]|$)" "${WORK_DIR}/added_code.tsv"
scan_risky_pattern "dangerouslySetInnerHTML" "^[^${TAB}]*${TAB}.*dangerouslySetInnerHTML" "${WORK_DIR}/added_code.tsv"
scan_risky_pattern "innerHTML assignment" "^[^${TAB}]*${TAB}.*innerHTML[[:space:]]*=" "${WORK_DIR}/added_code.tsv"
scan_risky_pattern "eval(" "^[^${TAB}]*${TAB}.*(${TAB}|[^[:alnum:]_])eval\(" "${WORK_DIR}/added_code.tsv"
scan_risky_pattern "empty catch block" "^[^${TAB}]*${TAB}.*catch[[:space:]]*(\([^)]*\))?[[:space:]]*\{[[:space:]]*\}" "${WORK_DIR}/added_code.tsv"

# TypeScript ': any' and 'as any' check restricted to .ts / .tsx files
grep -iE "\.tsx?${TAB}" "${WORK_DIR}/added_code.tsv" > "${WORK_DIR}/added_ts.tsv" 2>/dev/null || true
if [[ -s "${WORK_DIR}/added_ts.tsv" ]]; then
  scan_risky_pattern "TypeScript ': any'" "^[^${TAB}]*${TAB}.*:[[:space:]]*any([^[:alnum:]_]|$)" "${WORK_DIR}/added_ts.tsv"
  scan_risky_pattern "TypeScript 'as any'" "^[^${TAB}]*${TAB}.*(${TAB}|[^[:alnum:]_])as[[:space:]]+any([^[:alnum:]_]|$)" "${WORK_DIR}/added_ts.tsv"
fi

# Linter / type suppression detectors
scan_risky_pattern "@ts-ignore/@ts-nocheck suppression" "^[^${TAB}]*${TAB}.*@ts-(ignore|nocheck)([^[:alnum:]_]|$)" "${WORK_DIR}/added_code.tsv"
scan_risky_pattern "eslint-disable suppression" "^[^${TAB}]*${TAB}.*(${TAB}|[^[:alnum:]_])eslint-disable([^[:alnum:]_]|$)" "${WORK_DIR}/added_code.tsv"

grep -iE "\.dart${TAB}" "${WORK_DIR}/added_code.tsv" > "${WORK_DIR}/added_dart.tsv" 2>/dev/null || true
if [[ -s "${WORK_DIR}/added_dart.tsv" ]]; then
  scan_risky_pattern "Dart // ignore suppression" "^[^${TAB}]*${TAB}.*//[[:space:]]*ignore(_for_file)?:" "${WORK_DIR}/added_dart.tsv"
fi

grep -iE "\.py${TAB}" "${WORK_DIR}/added_code.tsv" > "${WORK_DIR}/added_py.tsv" 2>/dev/null || true
if [[ -s "${WORK_DIR}/added_py.tsv" ]]; then
  scan_risky_pattern "Python # type: ignore / # noqa suppression" "^[^${TAB}]*${TAB}.*#[[:space:]]*(type:[[:space:]]*ignore|noqa)([^[:alnum:]_]|$)" "${WORK_DIR}/added_py.tsv"
fi

# Orphan TODO/FIXME without issue ID like TODO(#123) or TODO(PROJ-123)
TODO_MATCHES="$(grep -E "^[^${TAB}]*${TAB}.*(${TAB}|[^[:alnum:]_])(TODO|FIXME)([^[:alnum:]_]|$)" "${WORK_DIR}/added_code.tsv" 2>/dev/null || true)"
if [[ -n "${TODO_MATCHES}" ]]; then
  printf '%s\n' "${TODO_MATCHES}" | while IFS="${TAB}" read -r f content; do
    [[ -n "${f}" ]] || continue
    if ! printf '%s' "${content}" | grep -E "(TODO|FIXME)[[:space:]]*\([[:space:]]*(#[0-9]+|[A-Z][A-Z0-9]+-[0-9]+)[[:space:]]*\)" >/dev/null 2>&1; then
      printf '%s: orphan TODO/FIXME without issue ID\n' "${f}" >> "${RISKY_RAW}"
    fi
  done
fi

# Deep nesting hint (>= 16 leading spaces or >= 4 leading tabs in added code lines)
scan_risky_pattern "deep nesting (>= 4 levels)" "^[^${TAB}]*${TAB}(${TAB}${TAB}${TAB}${TAB}+|                +)[^[:space:]]" "${WORK_DIR}/added_code.tsv"

if [[ -s "${RISKY_RAW}" ]]; then
  risky_total="$(wc -l < "${RISKY_RAW}" | tr -d ' ')"
  RISKY_UNIQUE="${WORK_DIR}/risky_unique.txt"
  RISKY_SHOWN="${WORK_DIR}/risky_shown.txt"
  sort -u "${RISKY_RAW}" > "${RISKY_UNIQUE}"
  unique_count="$(wc -l < "${RISKY_UNIQUE}" | tr -d ' ')"
  if [[ "${unique_count}" -gt 15 ]]; then
    head -n 15 "${RISKY_UNIQUE}" > "${RISKY_SHOWN}"
    printf '... and %d more\n' "$((unique_count - 15))" >> "${RISKY_SHOWN}"
  else
    cp "${RISKY_UNIQUE}" "${RISKY_SHOWN}"
  fi
  record_check "Debug / Risky Patterns" "WARN" \
    "${risky_total} risky/debug pattern occurrence(s) in added lines" \
    "${RISKY_SHOWN}"
else
  record_check "Debug / Risky Patterns" "PASS" \
    "No debug or risky patterns detected in added lines"
fi

# -----------------------------------------------------------------------------
# Check 6: Test Hygiene Check
# -----------------------------------------------------------------------------
WEAK_TESTS="${WORK_DIR}/weak_tests.txt"
: > "${WEAK_TESTS}"

ASSERT_REGEX="(^|[^[:alnum:]_])(assert|expect[[:space:]]*\(|should|verify[[:space:]]*\(|t\.(error|fatal)|fail[[:space:]]*\()"

count_assertions_for_file() {
  local tsv_file="$1"
  local target="$2"
  awk -F '\t' -v f="${target}" '$1 == f { print $2 }' "${tsv_file}" \
    | grep -iE "${ASSERT_REGEX}" 2>/dev/null | wc -l | tr -d ' ' || true
}

get_numstat_for_file() {
  local target="$1"
  awk -F '\t' -v f="${target}" '
    $NF == f {
      a = ($1 ~ /^[0-9]+$/) ? $1 : 0
      r = ($2 ~ /^[0-9]+$/) ? $2 : 0
      print a " " r
      found = 1
      exit
    }
    END { if (!found) print "0 0" }
  ' "${WORK_DIR}/numstat.txt"
}

while IFS="${TAB}" read -r st p1 p2; do
  [[ -n "${st}" ]] || continue
  [[ "${st}" != "A" ]] || continue
  target_path="${p2:-$p1}"
  if [[ "${st}" == "D" ]]; then
    target_path="${p1}"
  fi
  if ! is_test_file "${target_path}"; then
    continue
  fi
  if [[ "${st}" == "D" ]]; then
    printf '[D] %s (entire test file deleted)\n' "${target_path}" >> "${WEAK_TESTS}"
    continue
  fi
  read -r l_added l_removed <<< "$(get_numstat_for_file "${target_path}")"
  a_added="$(count_assertions_for_file "${WORK_DIR}/added.tsv" "${target_path}")"
  a_removed="$(count_assertions_for_file "${WORK_DIR}/removed.tsv" "${target_path}")"
  a_added="${a_added:-0}"
  a_removed="${a_removed:-0}"

  if [[ ( "${l_removed}" -gt 0 && "${l_removed}" -gt "${l_added}" ) || ( "${a_removed}" -gt 0 && "${a_removed}" -gt "${a_added}" ) ]]; then
    printf '[%s] %s (+%s/-%s lines, +%s/-%s assertions)\n' \
      "${st}" "${target_path}" "${l_added}" "${l_removed}" "${a_added}" "${a_removed}" >> "${WEAK_TESTS}"
  fi
done < "${WORK_DIR}/name_status.txt"

if [[ -s "${WEAK_TESTS}" ]]; then
  weak_count="$(wc -l < "${WEAK_TESTS}" | tr -d ' ')"
  record_check "Test Hygiene" "WARN" \
    "${weak_count} existing test file(s) lost lines/assertions without offsetting additions -- verify tests were not weakened" \
    "${WEAK_TESTS}"
else
  record_check "Test Hygiene" "PASS" \
    "No existing test files weakened"
fi

# -----------------------------------------------------------------------------
# Check 7: Optional Auto-Detected Stack Linters / Typecheckers (--run-linters)
# -----------------------------------------------------------------------------
if [[ "${RUN_LINTERS}" -eq 1 ]]; then
  LINTER_FAIL="${WORK_DIR}/linter_fail.txt"
  LINTER_WARN="${WORK_DIR}/linter_warn.txt"
  LINTER_PASS="${WORK_DIR}/linter_pass.txt"
  : > "${LINTER_FAIL}"
  : > "${LINTER_WARN}"
  : > "${LINTER_PASS}"

  run_stack_tool() {
    local label="$1"
    shift
    local out_file="${WORK_DIR}/tool_out.txt"
    if (cd "${REPO_DIR}" && "$@" >"${out_file}" 2>&1); then
      printf '%s\n' "${label}" >> "${LINTER_PASS}"
    else
      local snippet
      snippet="$(head -n 3 "${out_file}" | tr '\r\n' '  ' | sed -E 's/[[:space:]]+/ /g; s/^ //; s/ $//')"
      [[ -n "${snippet}" ]] || snippet="non-zero exit"
      printf '%s failed: %s\n' "${label}" "${snippet}" >> "${LINTER_FAIL}"
    fi
  }

  if [[ -f "${REPO_DIR}/tsconfig.json" ]]; then
    if [[ -x "${REPO_DIR}/node_modules/.bin/tsc" ]]; then
      run_stack_tool "tsc --noEmit" "${REPO_DIR}/node_modules/.bin/tsc" --noEmit
    else
      printf 'tsconfig.json detected but local node_modules/.bin/tsc not installed (skipped)\n' >> "${LINTER_WARN}"
    fi
  fi

  if [[ -f "${REPO_DIR}/pubspec.yaml" ]]; then
    if command -v dart >/dev/null 2>&1; then
      run_stack_tool "dart analyze" dart analyze
    else
      printf 'pubspec.yaml detected but dart not found on PATH (skipped)\n' >> "${LINTER_WARN}"
    fi
  fi

  if [[ -f "${REPO_DIR}/pyproject.toml" || -f "${REPO_DIR}/requirements.txt" ]]; then
    if command -v ruff >/dev/null 2>&1; then
      run_stack_tool "ruff check ." ruff check .
    else
      printf 'Python manifest detected but ruff not found on PATH (skipped)\n' >> "${LINTER_WARN}"
    fi
  fi

  if [[ -f "${REPO_DIR}/go.mod" ]]; then
    if command -v go >/dev/null 2>&1; then
      run_stack_tool "go vet ./..." go vet ./...
    else
      printf 'go.mod detected but go not found on PATH (skipped)\n' >> "${LINTER_WARN}"
    fi
  fi

  LINTER_DETAILS="${WORK_DIR}/linter_details.txt"
  cat "${LINTER_FAIL}" "${LINTER_WARN}" > "${LINTER_DETAILS}"

  if [[ -s "${LINTER_FAIL}" ]]; then
    lf_count="$(wc -l < "${LINTER_FAIL}" | tr -d ' ')"
    record_check "Stack Linters" "FAIL" "${lf_count} stack linter(s) failed" "${LINTER_DETAILS}"
  elif [[ -s "${LINTER_WARN}" && ! -s "${LINTER_PASS}" ]]; then
    record_check "Stack Linters" "WARN" "Detected stack tool(s) unavailable on PATH" "${LINTER_WARN}"
  elif [[ -s "${LINTER_PASS}" ]]; then
    passed_list="$(paste -sd ', ' "${LINTER_PASS}" 2>/dev/null || tr '\n' ',' < "${LINTER_PASS}" | sed 's/,$//; s/,/, /g')"
    record_check "Stack Linters" "PASS" "Passed: ${passed_list}" "${LINTER_WARN}"
  else
    record_check "Stack Linters" "PASS" "No supported language manifest detected (skipped)"
  fi
fi

# -----------------------------------------------------------------------------
# Render Report
# -----------------------------------------------------------------------------
echo ""
echo "=== Clean Vibe Coding -- PR Health Check ==="
if [[ -n "${CONFIG_LABEL}" ]]; then
  echo "Config   : ${CONFIG_LABEL}"
fi
echo "Mode     : ${MODE_LABEL}"
echo "Files    : ${CHANGED_FILE_COUNT} changed (+${TOTAL_ADDED} / -${TOTAL_REMOVED} lines, excluding lockfiles)"
echo ""
cat "${REPORT_FILE}"
echo ""
echo "Summary  : ${PASS_COUNT} PASS, ${WARN_COUNT} WARN, ${FAIL_COUNT} FAIL"

if [[ "${FAIL_COUNT}" -gt 0 ]]; then
  echo "Result   : FAIL (exit 1)"
  exit 1
elif [[ "${WARN_COUNT}" -gt 0 ]]; then
  echo "Result   : PASS WITH WARNINGS (exit 0)"
  exit 0
else
  echo "Result   : PASS (exit 0)"
  exit 0
fi
