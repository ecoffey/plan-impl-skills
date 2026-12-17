#!/usr/bin/env bash
# Resolves a philosophize scope. Usage: resolve-scope.sh [diff | branch [base] | whole | <path/glob>]
# Prints scope=, base= (a commit to diff against, empty for whole/path), then one file= line
# per file in scope (relative to the repo root). Always exits 0.
#   diff         uncommitted changes vs HEAD, plus untracked files
#   branch [b]   changes since the merge-base with b (default branch if omitted), plus uncommitted
#   whole        every tracked file
#   <path/glob>  tracked files matching a git glob pathspec
#   (no arg)     branch on a non-default branch; diff on a dirty default branch; else scope=ask
# Keywords win over paths: use ./branch to mean a directory named branch.
set -u

if ! ROOT="$(git rev-parse --show-toplevel 2>/dev/null)"; then
  printf 'scope=error\nbase=\nwarning=not inside a git repository\n'
  exit 0
fi
cd "$ROOT" || exit 0

default_branch() {
  local b c
  b="$(git symbolic-ref --short refs/remotes/origin/HEAD 2>/dev/null)"
  if [ -n "$b" ]; then printf '%s' "${b#origin/}"; return; fi
  for c in main master; do
    if git show-ref --verify --quiet "refs/heads/$c"; then printf '%s' "$c"; return; fi
  done
  printf 'main'
}

# ref_for NAME: the local branch if it exists, else origin/NAME.
ref_for() {
  if git rev-parse --verify --quiet "$1^{commit}" >/dev/null; then printf '%s' "$1"; else printf 'origin/%s' "$1"; fi
}

changed_since() {
  { git diff --name-only "$1"; git ls-files --others --exclude-standard; } | LC_ALL=C sort -u
}

emit() {
  printf 'scope=%s\nbase=%s\n' "$1" "$2"
  sed 's/^/file=/'
}

mode="${1:-}"
if [ -z "$mode" ]; then
  current="$(git rev-parse --abbrev-ref HEAD)"
  if [ "$current" != "$(default_branch)" ]; then
    mode=branch
  elif [ -n "$(git status --porcelain)" ]; then
    mode=diff
  else
    printf 'scope=ask\nbase=\n'
    exit 0
  fi
fi

case "$mode" in
  diff)
    changed_since HEAD | emit diff "$(git rev-parse HEAD)"
    ;;
  branch)
    target="$(ref_for "${2:-$(default_branch)}")"
    if ! base="$(git merge-base HEAD "$target" 2>/dev/null)"; then
      printf 'scope=error\nbase=\nwarning=no merge-base between HEAD and %s\n' "$target"
      exit 0
    fi
    changed_since "$base" | emit branch "$base"
    ;;
  whole)
    git ls-files | emit whole ""
    ;;
  *)
    git ls-files -- ":(glob)${mode#./}" | emit path ""
    ;;
esac
