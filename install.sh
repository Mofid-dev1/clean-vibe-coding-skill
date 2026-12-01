#!/usr/bin/env bash
set -euo pipefail

# Install the clean-vibe-coding skill for one or more AI coding agents.
# Usage:
#   ./install.sh --target claude --scope global
#   ./install.sh --target codex --scope project --project-dir /path/to/repo
#   ./install.sh --target all --scope global

TARGET="all"
SCOPE="global"
PROJECT_DIR="$(pwd)"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --target|-t) TARGET="$2"; shift 2 ;;
    --scope|-s) SCOPE="$2"; shift 2 ;;
    --project-dir|-p) PROJECT_DIR="$2"; shift 2 ;;
    --help|-h)
      echo "Usage: $0 [--target antigravity|claude|codex|cursor|copilot|gemini|agents|opencode|all] [--scope global|project] [--project-dir DIR]"
      exit 0
      ;;
    *) echo "Unknown option: $1" >&2; exit 1 ;;
  esac
done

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
