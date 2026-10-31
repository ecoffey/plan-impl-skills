#!/usr/bin/env bash
# Resolves the plans directory for the current repo, honoring personal
# overrides under ~/.plan-impl/. Cascade (most specific wins):
#   1. ~/.plan-impl/projects/<sanitized-repo-root>  (per-project override)
#   2. ~/.plan-impl/plans-dir                       (global template, supports <project>)
#   3. <repo-root>/_plans                           (default)
# Usage: find-plans-dir.sh
# Prints the resolved absolute plans directory path to stdout. Always succeeds.
set -u

REPO_ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
DEFAULT="$REPO_ROOT/_plans"
SANITIZED="$(printf '%s' "$REPO_ROOT" | tr '/' '_')"
PROJECT_OVERRIDE="$HOME/.plan-impl/projects/$SANITIZED"
GLOBAL_TEMPLATE_FILE="$HOME/.plan-impl/plans-dir"

resolve_path() {
  raw="$1"
  case "$raw" in
    "~") raw="$HOME" ;;
    "~/"*) raw="$HOME/${raw#\~/}" ;;
  esac
  raw="${raw#./}"
  case "$raw" in
    /*) printf '%s\n' "$raw" ;;
    *) printf '%s\n' "$REPO_ROOT/$raw" ;;
  esac
}

if [ -f "$PROJECT_OVERRIDE" ]; then
  VALUE="$(head -n1 "$PROJECT_OVERRIDE" | tr -d '[:space:]')"
  if [ -n "$VALUE" ]; then
    resolve_path "$VALUE"
    exit 0
  fi
fi

if [ -f "$GLOBAL_TEMPLATE_FILE" ]; then
  TEMPLATE="$(head -n1 "$GLOBAL_TEMPLATE_FILE" | tr -d '[:space:]')"
  if [ -n "$TEMPLATE" ]; then
    BASENAME="$(basename "$REPO_ROOT")"
    TEMPLATE="${TEMPLATE//<project>/$BASENAME}"
    resolve_path "$TEMPLATE"
    exit 0
  fi
fi

printf '%s\n' "$DEFAULT"
