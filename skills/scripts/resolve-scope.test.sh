#!/usr/bin/env bash
set -u
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
SCRIPT="$SCRIPT_DIR/resolve-scope.sh"
. "$SCRIPT_DIR/test-lib.sh"

REPO="$(mktemp -d)"
NONGIT="$(mktemp -d)"
trap 'rm -rf "$REPO" "$NONGIT"' EXIT

run() { (cd "${DIR:-$REPO}" && bash "$SCRIPT" "$@"); }
files() { printf '%s\n' "$1" | sed -n 's/^file=//p' | tr '\n' ' ' | sed 's/ $//'; }
commit() { (cd "$REPO" && git add -A && git -c user.name=t -c user.email=t@t commit -qm "$1"); }

# Leaves HEAD on main with one commit containing src/a.py and docs/readme.md.
( cd "$REPO" && git init -q -b main && mkdir -p src/deep docs && echo a > src/a.py && echo r > docs/readme.md )
commit init

assert_eq "default branch falls back to main without origin/HEAD; clean main asks" "ask" "$(field scope "$(run)")"

echo b > "$REPO/src/a.py"
echo n > "$REPO/new.txt"
OUT="$(run)"
assert_eq "no argument on dirty default branch is diff" "diff" "$(field scope "$OUT")"
OUT="$(run diff)"
assert_eq "diff scope lists uncommitted and untracked files" "new.txt src/a.py" "$(files "$OUT")"
assert_eq "diff scope base is HEAD" "$(cd "$REPO" && git rev-parse HEAD)" "$(field base "$OUT")"
commit dirty

# Leaves HEAD on feature, one commit ahead of main, plus an uncommitted file.
( cd "$REPO" && git checkout -qb feature && echo c > src/deep/c.py )
commit feature
echo u > "$REPO/docs/u.md"
MB="$(cd "$REPO" && git merge-base HEAD main)"
OUT="$(run)"
assert_eq "no argument on feature branch is branch" "branch" "$(field scope "$OUT")"
assert_eq "branch scope uses merge-base with default branch" "$MB" "$(field base "$OUT")"
assert_eq "branch scope includes committed and uncommitted changes" "docs/u.md src/deep/c.py" "$(files "$OUT")"

( cd "$REPO" && git branch -q older HEAD~1 )
assert_eq "branch scope with explicit base" "docs/u.md src/deep/c.py" "$(files "$(run branch older)")"
assert_eq "branch scope with unknown base reports error" "error" "$(field scope "$(run branch nosuch)")"

assert_eq "whole scope lists tracked files only" "docs/readme.md new.txt src/a.py src/deep/c.py" "$(files "$(run whole)" | tr ' ' '\n' | LC_ALL=C sort | tr '\n' ' ' | sed 's/ $//')"
assert_eq "path scope expands glob relative to repo root" "src/a.py src/deep/c.py" "$(files "$(DIR="$REPO/docs" run 'src/**/*.py')")"
assert_eq "path scope accepts a directory" "src/a.py src/deep/c.py" "$(files "$(run ./src)")"

assert_eq "outside a git repo reports error" "error" "$(field scope "$(DIR="$NONGIT" run)")"

finish
