#!/usr/bin/env bash
set -euo pipefail

# Validates the clean-vibe-coding skill package:
#   1. SKILL.md exists and starts with valid YAML frontmatter containing name: and description:
#   2. SKILL.md stays concise (<= 120 lines by default) for token-efficient auto-routing
#   3. Every relative link in SKILL.md and workflows/*.md resolves to an existing file
#   4. Every workflow under workflows/*.md stays concise (<= 90 lines by default)
#   5. Every .sh file has strict Unix LF line endings (zero CR / 0x0D bytes)
#
# Usage:
#   ./validate-skill.sh [--skill-dir DIR] [--max-lines N] [--max-workflow-lines N]

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SKILL_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
MAX_LINES=120
MAX_WORKFLOW_LINES=90

usage() {
  cat <<'EOF'
Usage: validate-skill.sh [OPTIONS]

Options:
  --skill-dir DIR         Path to the clean-vibe-coding skill directory (default: parent of scripts/)
  --max-lines N           Maximum allowed lines in SKILL.md (default: 120)
  --max-workflow-lines N  Maximum allowed lines per workflow file (default: 90)
  --help, -h              Show this help message
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --skill-dir)
      [[ $# -ge 2 ]] || { echo "Error: --skill-dir requires an argument" >&2; exit 1; }
      SKILL_DIR="$2"; shift 2 ;;
    --max-lines)
      [[ $# -ge 2 ]] || { echo "Error: --max-lines requires an argument" >&2; exit 1; }
      MAX_LINES="$2"; shift 2 ;;
    --max-workflow-lines)
      [[ $# -ge 2 ]] || { echo "Error: --max-workflow-lines requires an argument" >&2; exit 1; }
      MAX_WORKFLOW_LINES="$2"; shift 2 ;;
    --help|-h)
      usage; exit 0 ;;
    *)
      echo "Error: Unknown option: $1" >&2
      usage >&2
      exit 1 ;;
  esac
done

if ! [[ "${MAX_LINES}" =~ ^[0-9]+$ ]] || [[ "${MAX_LINES}" -lt 1 ]]; then
  echo "Error: --max-lines must be a positive integer." >&2
  exit 1
fi

if [[ ! -d "${SKILL_DIR}" ]]; then
  echo "Error: Skill directory not found: ${SKILL_DIR}" >&2
  exit 1
fi

SKILL_DIR="$(cd "${SKILL_DIR}" && pwd)"
SKILL_FILE="${SKILL_DIR}/SKILL.md"

WORK_DIR="$(mktemp -d)"
trap 'rm -rf "${WORK_DIR}"' EXIT

REPORT_FILE="${WORK_DIR}/report.txt"
: > "${REPORT_FILE}"
FAIL_COUNT=0

record_check() {
  local name="$1"
  local status="$2"
  local summary="$3"
  local details_file="${4:-}"

  if [[ "${status}" == "FAIL" ]]; then
    FAIL_COUNT=$((FAIL_COUNT + 1))
  fi

  printf '[%s] %-22s : %s\n' "${status}" "${name}" "${summary}" >> "${REPORT_FILE}"
  if [[ -n "${details_file}" && -s "${details_file}" ]]; then
    while IFS= read -r d; do
      [[ -n "${d}" ]] || continue
      printf '       - %s\n' "${d}" >> "${REPORT_FILE}"
    done < "${details_file}"
  fi
}

# -----------------------------------------------------------------------------
# Check 1: SKILL.md exists & valid YAML frontmatter with name: and description:
# -----------------------------------------------------------------------------
if [[ ! -f "${SKILL_FILE}" ]]; then
  record_check "SKILL.md Exists" "FAIL" "Missing ${SKILL_FILE}"
else
  record_check "SKILL.md Exists" "PASS" "Found ${SKILL_FILE}"

  FM_ERRORS="${WORK_DIR}/fm_errors.txt"
  : > "${FM_ERRORS}"

  awk -v err_file="${FM_ERRORS}" '
    {
      sub(/\r$/, "", $0)
      lines[NR] = $0
    }
    END {
      if (NR == 0 || lines[1] != "---") {
        print "Line 1 must be '\''---'\'' to start YAML frontmatter" >> err_file
        exit 0
      }
      closing = 0
      for (i = 2; i <= NR; i++) {
        if (lines[i] == "---") {
          closing = i
          break
        }
      }
      if (closing == 0) {
        print "Missing closing '\''---'\'' for YAML frontmatter" >> err_file
        exit 0
      }
      has_name = 0
      has_desc = 0
      for (i = 2; i < closing; i++) {
        if (lines[i] ~ /^name[[:space:]]*:[[:space:]]*[^[:space:]]/) {
          has_name = 1
        }
        if (lines[i] ~ /^description[[:space:]]*:/) {
          val = lines[i]
          sub(/^description[[:space:]]*:[[:space:]]*/, "", val)
          sub(/[[:space:]]+$/, "", val)
          if (val ~ /^[>|][-+]?$/) {
            if ((i + 1) < closing && lines[i + 1] ~ /^[[:space:]]+[^[:space:]]/) {
              has_desc = 1
            }
          } else if (val != "") {
            has_desc = 1
          }
        }
      }
      if (!has_name) {
        print "Frontmatter missing non-empty '\''name:'\'' field" >> err_file
      }
      if (!has_desc) {
        print "Frontmatter missing non-empty '\''description:'\'' field" >> err_file
      }
    }
  ' "${SKILL_FILE}"

  if [[ -s "${FM_ERRORS}" ]]; then
    record_check "YAML Frontmatter" "FAIL" "Invalid YAML frontmatter in SKILL.md" "${FM_ERRORS}"
  else
    record_check "YAML Frontmatter" "PASS" "Valid frontmatter with name: and description:"
  fi

  # ---------------------------------------------------------------------------
  # Check 2: Conciseness (<= MAX_LINES)
  # ---------------------------------------------------------------------------
  LINE_COUNT="$(awk 'END { print NR }' "${SKILL_FILE}")"
  if [[ "${LINE_COUNT}" -le "${MAX_LINES}" ]]; then
    record_check "SKILL.md Conciseness" "PASS" "${LINE_COUNT} lines (limit <= ${MAX_LINES})"
  else
    record_check "SKILL.md Conciseness" "FAIL" "${LINE_COUNT} lines exceeds progressive-disclosure limit of ${MAX_LINES}"
  fi

  # ---------------------------------------------------------------------------
  # Check 3: Relative links in SKILL.md and workflows/*.md
  # ---------------------------------------------------------------------------
  LINKS_FILE="${WORK_DIR}/links.txt"
  BROKEN_LINKS="${WORK_DIR}/broken_links.txt"
  : > "${LINKS_FILE}"
  : > "${BROKEN_LINKS}"

  grep -Eo '\./(workflows|references|scripts)/[A-Za-z0-9._/-]+' "${SKILL_FILE}" 2>/dev/null \
    | sed 's/\.$//' | sort -u > "${LINKS_FILE}" || true

  LINK_COUNT=0
  while IFS= read -r rel; do
    [[ -n "${rel}" ]] || continue
    LINK_COUNT=$((LINK_COUNT + 1))
    clean_rel="${rel#./}"
    target="${SKILL_DIR}/${clean_rel}"
    if [[ ! -f "${target}" ]]; then
      printf 'SKILL.md: %s -> missing (%s)\n' "${rel}" "${target}" >> "${BROKEN_LINKS}"
    fi
  done < "${LINKS_FILE}"

  WORKFLOWS_DIR="${SKILL_DIR}/workflows"
  WF_COUNT=0
  WF_MAX_OBSERVED=0
  OVERSIZED_WF="${WORK_DIR}/oversized_wf.txt"
  : > "${OVERSIZED_WF}"

  if [[ -d "${WORKFLOWS_DIR}" ]]; then
    while IFS= read -r wf_file; do
      [[ -n "${wf_file}" ]] || continue
      WF_COUNT=$((WF_COUNT + 1))
      wf_base="$(basename "${wf_file}")"
      wf_lines="$(awk 'END { print NR }' "${wf_file}")"
      if [[ "${wf_lines}" -gt "${WF_MAX_OBSERVED}" ]]; then
        WF_MAX_OBSERVED="${wf_lines}"
      fi
      if [[ "${wf_lines}" -gt "${MAX_WORKFLOW_LINES}" ]]; then
        printf 'workflows/%s: %s lines (limit <= %s)\n' "${wf_base}" "${wf_lines}" "${MAX_WORKFLOW_LINES}" >> "${OVERSIZED_WF}"
      fi

      WF_LINKS="${WORK_DIR}/wf_links_${WF_COUNT}.txt"
      grep -Eo '\.\./(references|scripts)/[A-Za-z0-9._/-]+' "${wf_file}" 2>/dev/null \
        | sed 's/\.$//' | sort -u > "${WF_LINKS}" || true
      while IFS= read -r rel; do
        [[ -n "${rel}" ]] || continue
        LINK_COUNT=$((LINK_COUNT + 1))
        clean_rel="${rel#../}"
        target="${SKILL_DIR}/${clean_rel}"
        if [[ ! -f "${target}" ]]; then
          printf 'workflows/%s: %s -> missing (%s)\n' "${wf_base}" "${rel}" "${target}" >> "${BROKEN_LINKS}"
        fi
      done < "${WF_LINKS}"
    done < <(find "${WORKFLOWS_DIR}" -maxdepth 1 -type f -name '*.md' | sort)
  fi

  if [[ -s "${BROKEN_LINKS}" ]]; then
    broken_count="$(wc -l < "${BROKEN_LINKS}" | tr -d ' ')"
    record_check "Relative Links" "FAIL" "${broken_count} broken link(s) out of ${LINK_COUNT} checked" "${BROKEN_LINKS}"
  else
    record_check "Relative Links" "PASS" "All ${LINK_COUNT} relative link(s) resolved (SKILL.md + workflows)"
  fi

  # ---------------------------------------------------------------------------
  # Check 4: Workflow Conciseness Budget (each workflows/*.md <= MAX_WORKFLOW_LINES)
  # ---------------------------------------------------------------------------
  if [[ "${WF_COUNT}" -eq 0 ]]; then
    record_check "Workflow Token Budget" "FAIL" "No workflow modules found under ${WORKFLOWS_DIR}"
  elif [[ -s "${OVERSIZED_WF}" ]]; then
    over_count="$(wc -l < "${OVERSIZED_WF}" | tr -d ' ')"
    record_check "Workflow Token Budget" "FAIL" "${over_count} workflow(s) exceed ${MAX_WORKFLOW_LINES} lines" "${OVERSIZED_WF}"
  else
    record_check "Workflow Token Budget" "PASS" "All ${WF_COUNT} workflow(s) concise (max ${WF_MAX_OBSERVED} lines <= ${MAX_WORKFLOW_LINES})"
  fi
fi

# -----------------------------------------------------------------------------
# Check 4: Zero CRLF (\r / 0x0D) bytes in all .sh files
# -----------------------------------------------------------------------------
SH_LIST="${WORK_DIR}/sh_files.txt"
CRLF_ERRORS="${WORK_DIR}/crlf_errors.txt"
: > "${SH_LIST}"
: > "${CRLF_ERRORS}"

find "${SKILL_DIR}" -type f -name '*.sh' >> "${SH_LIST}"

# If inside the skill repo (<repo>/skills/clean-vibe-coding), also check repo install.sh
PARENT_DIR="$(dirname "${SKILL_DIR}")"
if [[ "$(basename "${PARENT_DIR}")" == "skills" ]]; then
  REPO_ROOT="$(dirname "${PARENT_DIR}")"
  if [[ -f "${REPO_ROOT}/install.sh" ]]; then
    printf '%s\n' "${REPO_ROOT}/install.sh" >> "${SH_LIST}"
  fi
fi

SH_UNIQUE="${WORK_DIR}/sh_unique.txt"
sort -u "${SH_LIST}" > "${SH_UNIQUE}"

SH_COUNT=0
while IFS= read -r sh_file; do
  [[ -n "${sh_file}" ]] || continue
  SH_COUNT=$((SH_COUNT + 1))
  cr_bytes="$(LC_ALL=C tr -cd '\r' < "${sh_file}" | wc -c | tr -d ' ')"
  if [[ "${cr_bytes}" -gt 0 ]]; then
    printf '%s (%s CR byte(s))\n' "${sh_file}" "${cr_bytes}" >> "${CRLF_ERRORS}"
  fi
done < "${SH_UNIQUE}"

if [[ -s "${CRLF_ERRORS}" ]]; then
  crlf_count="$(wc -l < "${CRLF_ERRORS}" | tr -d ' ')"
  record_check "Shell LF Endings" "FAIL" "${crlf_count} .sh file(s) contain CR (0x0D) bytes" "${CRLF_ERRORS}"
else
  record_check "Shell LF Endings" "PASS" "All ${SH_COUNT} .sh file(s) have clean Unix LF endings (0 CR bytes)"
fi

# -----------------------------------------------------------------------------
# Render Report
# -----------------------------------------------------------------------------
echo ""
echo "=== Clean Vibe Coding -- Skill Validator ==="
echo "SkillDir : ${SKILL_DIR}"
echo ""
cat "${REPORT_FILE}"
echo ""

if [[ "${FAIL_COUNT}" -gt 0 ]]; then
  echo "Result   : FAIL (${FAIL_COUNT} failed check(s), exit 1)"
  exit 1
else
  echo "Result   : PASS (exit 0)"
  exit 0
fi
