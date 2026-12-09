#!/usr/bin/env bash
set -euo pipefail

# Install the clean-vibe-coding skill for one or more AI coding agents.
# Usage:
#   ./install.sh --target claude --scope global
#   ./install.sh --target codex --scope project --project-dir /path/to/repo
#   ./install.sh --target all --scope project --project-dir /path/to/repo --with-templates --mode solo
#   ./install.sh --target all --scope project --project-dir /path/to/repo --with-templates --mode team
#   ./install.sh --target all --scope global

TARGET="all"
SCOPE="global"
PROJECT_DIR="$(pwd)"
WITH_TEMPLATES=0
MODE="team"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --target|-t) TARGET="$2"; shift 2 ;;
    --scope|-s) SCOPE="$2"; shift 2 ;;
    --project-dir|-p) PROJECT_DIR="$2"; shift 2 ;;
    --with-templates) WITH_TEMPLATES=1; shift ;;
    --mode|-m) MODE="$2"; shift 2 ;;
    --help|-h)
      echo "Usage: $0 [--target antigravity|claude|codex|cursor|copilot|gemini|agents|opencode|all] [--scope global|project] [--project-dir DIR] [--with-templates] [--mode solo|team|enterprise]"
      exit 0
      ;;
    *) echo "Unknown option: $1" >&2; exit 1 ;;
  esac
done

case "${MODE}" in
  solo|team|enterprise) ;;
  *) echo "Unknown mode: ${MODE} (use solo, team, or enterprise)" >&2; exit 1 ;;
esac

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SKILL_NAME="clean-vibe-coding"
SOURCE_DIR="${SCRIPT_DIR}/skills/${SKILL_NAME}"

if [[ ! -f "${SOURCE_DIR}/SKILL.md" ]]; then
  echo "Error: Skill source not found at ${SOURCE_DIR}" >&2
  exit 1
fi

dest_for() {
  local agent="$1"
  if [[ "${SCOPE}" == "global" ]]; then
    case "${agent}" in
      antigravity) echo "${HOME}/.gemini/config/skills/${SKILL_NAME}" ;;
      claude)      echo "${HOME}/.claude/skills/${SKILL_NAME}" ;;
      codex)       echo "${HOME}/.codex/skills/${SKILL_NAME}" ;;
      cursor)      echo "${HOME}/.cursor/skills/${SKILL_NAME}" ;;
      copilot)     echo "${HOME}/.copilot/skills/${SKILL_NAME}" ;;
      gemini)      echo "${HOME}/.gemini/skills/${SKILL_NAME}" ;;
      agents)      echo "${HOME}/.agents/skills/${SKILL_NAME}" ;;
      opencode)    echo "${HOME}/.config/opencode/skills/${SKILL_NAME}" ;;
      *) echo "Unknown target: ${agent}" >&2; exit 1 ;;
    esac
  elif [[ "${SCOPE}" == "project" ]]; then
    case "${agent}" in
      antigravity|codex|agents) echo "${PROJECT_DIR}/.agents/skills/${SKILL_NAME}" ;;
      claude)   echo "${PROJECT_DIR}/.claude/skills/${SKILL_NAME}" ;;
      cursor)   echo "${PROJECT_DIR}/.cursor/skills/${SKILL_NAME}" ;;
      copilot)  echo "${PROJECT_DIR}/.github/skills/${SKILL_NAME}" ;;
      gemini)   echo "${PROJECT_DIR}/.gemini/skills/${SKILL_NAME}" ;;
      opencode) echo "${PROJECT_DIR}/.opencode/skills/${SKILL_NAME}" ;;
      *) echo "Unknown target: ${agent}" >&2; exit 1 ;;
    esac
  else
    echo "Unknown scope: ${SCOPE} (use global or project)" >&2
    exit 1
  fi
}

if [[ "${TARGET}" == "all" ]]; then
  AGENTS=(antigravity claude codex cursor copilot gemini agents opencode)
else
  AGENTS=("${TARGET}")
fi

SEEN=""
for agent in "${AGENTS[@]}"; do
  DEST="$(dest_for "${agent}")"
  if [[ "${SEEN}" == *"|${DEST}|"* ]]; then
    continue
  fi
  SEEN="${SEEN}|${DEST}|"
  mkdir -p "$(dirname "${DEST}")"
  rm -rf "${DEST}"
  cp -R "${SOURCE_DIR}" "${DEST}"
  echo "[OK] Installed (${SCOPE}) -> ${DEST}"
done

copy_template_if_missing() {
  local src_rel="$1"
  local dst_rel="$2"
  local src_file="${SCRIPT_DIR}/templates/${src_rel}"
  local dst_file="${PROJECT_DIR}/${dst_rel}"

  if [[ ! -f "${src_file}" ]]; then
    echo "[WARN] Template source not found, skipping -> ${src_file}"
    return 0
  fi
  if [[ -e "${dst_file}" ]]; then
    echo "[SKIP] Exists (kept unchanged) -> ${dst_file}"
    return 0
  fi
  mkdir -p "$(dirname "${dst_file}")"
  cp "${src_file}" "${dst_file}"
  echo "[OK] Copied template -> ${dst_file}"
}

if [[ "${WITH_TEMPLATES}" -eq 1 ]]; then
  if [[ "${SCOPE}" != "project" ]]; then
    echo "[SKIP] --with-templates only applies when --scope is 'project' (skipped for global scope)."
  else
    copy_template_if_missing "AGENTS.md" "AGENTS.md"
    if [[ "${MODE}" != "solo" ]]; then
      copy_template_if_missing "pull_request_template.md" ".github/PULL_REQUEST_TEMPLATE.md"
      copy_template_if_missing "ADR_TEMPLATE.md" "docs/decisions/0000-template.md"
      copy_template_if_missing "SECURITY_CHECKLIST.md" "docs/security-checklist.md"
      copy_template_if_missing "ci-quality-gate.yml" ".github/workflows/clean-vibe-gate.yml"
    fi

    CVC_DST="${PROJECT_DIR}/.cvcrc.json"
    if [[ -e "${CVC_DST}" ]]; then
      echo "[SKIP] Exists (kept unchanged) -> ${CVC_DST}"
    else
      STRICT_JSON="false"
      LINTERS_JSON="true"
      if [[ "${MODE}" == "enterprise" ]]; then
        STRICT_JSON="true"
      fi
      if [[ "${MODE}" == "solo" ]]; then
        LINTERS_JSON="false"
      fi
      cat > "${CVC_DST}" <<EOF
{
  "mode": "${MODE}",
  "maxPrLines": 400,
  "strict": ${STRICT_JSON},
  "runLinters": ${LINTERS_JSON},
  "excludePaths": []
}
EOF
      echo "[OK] Created config (mode=${MODE}) -> ${CVC_DST}"
    fi
  fi
fi
