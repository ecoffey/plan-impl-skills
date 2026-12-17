#!/usr/bin/env bash
# Resolves plan-impl configuration for the current repo and prints key=value lines:
#   repo_root=, project_key=, plans_dir=, review=, reference.<DOC>=, warning= (zero or more)
# Sources, most specific wins:
#   1. ~/.plan-impl/projects/<project_key>   key=value; a lone bare line means plans_dir (legacy)
#   2. ~/.plan-impl/config                   key=value
#   3. ~/.plan-impl/plans-dir                legacy plans_dir template
#   4. defaults: plans_dir=_plans, review=inbox, references from the plugin
# Every printed path is absolute. Never fails: bad input becomes a default plus a warning.
# Worktrees share the main checkout's project_key and <project>, so config and handoffs follow
# them; relative paths still resolve against the worktree's own root.
set -u

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
PLUGIN_REFS="$(cd "$SCRIPT_DIR/../references" && pwd -P)"
REPO_ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd -P)"
# The main checkout's root: the parent of the shared .git directory (same as REPO_ROOT outside a worktree).
MAIN_ROOT="$REPO_ROOT"
COMMON_DIR="$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null || true)"
case "$COMMON_DIR" in */.git) MAIN_ROOT="${COMMON_DIR%/.git}" ;; esac
PROJECT="$(basename "$MAIN_ROOT")"
# Percent-encode % and _ before mapping / to _, so every path gets its own key
# (/a/b_c -> _a_b%5Fc, /a_b/c -> _a%5Fb_c). Paths without _ or % keep the plain form.
PROJECT_KEY="$(printf '%s' "$MAIN_ROOT" | sed -e 's/%/%25/g' -e 's/_/%5F/g' -e 's|/|_|g')"
CONFIG_HOME="$HOME/.plan-impl"
PROJECT_FILE="$CONFIG_HOME/projects/$PROJECT_KEY"
GLOBAL_FILE="$CONFIG_HOME/config"
LEGACY_PLANS_FILE="$CONFIG_HOME/plans-dir"
REFERENCE_DOCS="PHILOSOPHY.md IMPLEMENTATION_STRATEGY.md TESTING_STRATEGY.md"

plans_dir=""
references_dir=""
review=""
WARNINGS=""

warn() { WARNINGS="${WARNINGS}warning=$1
"; }

trim() {
  local s="$1"
  s="${s#"${s%%[![:space:]]*}"}"
  s="${s%"${s##*[![:space:]]}"}"
  printf '%s' "$s"
}

# set_key FILE KEY VALUE: empty values are ignored so they fall through to lower layers.
set_key() {
  [ -z "$3" ] && return 0
  case "$2" in
    plans_dir) plans_dir="$3" ;;
    references_dir) references_dir="$3" ;;
    review)
      case "$3" in
        inbox|annotate) review="$3" ;;
        *) warn "invalid review value '$3' in $1 (use inbox or annotate); ignored" ;;
      esac
      ;;
    *) warn "unknown key '$2' in $1" ;;
  esac
}

# read_config FILE ALLOW_BARE: a line without '=' is plans_dir only when ALLOW_BARE is yes.
read_config() {
  local file="$1" allow_bare="$2" line
  [ -f "$file" ] || return 0
  while IFS= read -r line || [ -n "$line" ]; do
    line="$(printf '%s' "$line" | sed -E 's/(^|[[:space:]])#.*$//')"
    line="$(trim "$line")"
    [ -z "$line" ] && continue
    case "$line" in
      *=*) set_key "$file" "$(trim "${line%%=*}")" "$(trim "${line#*=}")" ;;
      *)
        if [ "$allow_bare" = yes ]; then
          set_key "$file" plans_dir "$line"
        else
          warn "ignored line without '=' in $file: $line"
        fi
        ;;
    esac
  done < "$file"
}

# resolve_path VALUE: expands ~ and <project>; relative paths resolve against the repo root.
resolve_path() {
  local raw="$1"
  raw="${raw//<project>/$PROJECT}"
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

if [ -f "$LEGACY_PLANS_FILE" ]; then
  set_key "$LEGACY_PLANS_FILE" plans_dir "$(trim "$(head -n1 "$LEGACY_PLANS_FILE")")"
fi
read_config "$GLOBAL_FILE" no
read_config "$PROJECT_FILE" yes

# Invalid values were rejected per layer in set_key, so only the default is left to apply.
[ -z "$review" ] && review=inbox

refs_abs=""
if [ -n "$references_dir" ]; then
  refs_abs="$(resolve_path "$references_dir")"
  [ -d "$refs_abs" ] || warn "references_dir $refs_abs does not exist; using plugin defaults"
else
  [ -d "$REPO_ROOT/philosophy" ] && warn "$REPO_ROOT/philosophy is no longer used implicitly; add 'references_dir=./philosophy' to $PROJECT_FILE"
  [ -d "$CONFIG_HOME/philosophy" ] && warn "$CONFIG_HOME/philosophy is no longer used implicitly; add 'references_dir=~/.plan-impl/philosophy' to $GLOBAL_FILE"
fi

printf 'repo_root=%s\n' "$REPO_ROOT"
printf 'project_key=%s\n' "$PROJECT_KEY"
printf 'plans_dir=%s\n' "$(resolve_path "${plans_dir:-_plans}")"
printf 'review=%s\n' "$review"
for doc in $REFERENCE_DOCS; do
  if [ -n "$refs_abs" ] && [ -f "$refs_abs/$doc" ]; then
    printf 'reference.%s=%s\n' "$doc" "$refs_abs/$doc"
  else
    printf 'reference.%s=%s\n' "$doc" "$PLUGIN_REFS/$doc"
  fi
done
printf '%s' "$WARNINGS"
