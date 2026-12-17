#!/usr/bin/env bash
set -u
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
SCRIPT="$SCRIPT_DIR/plan-impl-config.sh"
PLUGIN_REFS="$(cd "$SCRIPT_DIR/../references" && pwd -P)"
. "$SCRIPT_DIR/test-lib.sh"

TESTHOME="$(mktemp -d)"
REPO="$(mktemp -d)"
NONGIT="$(mktemp -d)"
WTBASE="$(mktemp -d)"
trap 'rm -rf "$TESTHOME" "$REPO" "$NONGIT" "$WTBASE"' EXIT

( cd "$REPO" && git init -q && mkdir -p sub/deeper )
REPO="$(cd "$REPO" && git rev-parse --show-toplevel)"
NONGIT="$(cd "$NONGIT" && pwd -P)"
TESTHOME="$(cd "$TESTHOME" && pwd -P)"
# Project key: percent-encode % and _, then map / to _ (mirrors plan-impl-config.sh).
KEY="$(printf '%s' "$REPO" | sed -e 's/%/%25/g' -e 's/_/%5F/g' -e 's|/|_|g')"
CFG="$TESTHOME/.plan-impl"
PROJ="$CFG/projects/$KEY"

# run [DIR]: run the resolver from DIR (default: repo root) with the test HOME.
run() { (cd "${1:-$REPO}" && HOME="$TESTHOME" bash "$SCRIPT"); }
reset() { rm -rf "$CFG" "$REPO/philosophy"; mkdir -p "$CFG/projects"; }

reset
OUT="$(run)"
assert_eq "no config files gives defaults: plans_dir" "$REPO/_plans" "$(field plans_dir "$OUT")"
assert_eq "no config files gives defaults: review" "inbox" "$(field review "$OUT")"
assert_eq "no config files gives defaults: reference" "$PLUGIN_REFS/PHILOSOPHY.md" "$(field reference.PHILOSOPHY.md "$OUT")"
assert_eq "no config files gives defaults: project_key" "$KEY" "$(field project_key "$OUT")"
assert_eq "no config files gives defaults: no warnings" "0" "$(count_lines warning "$OUT")"

reset
echo 'plans_dir=~/plans/<project>' > "$CFG/config"
assert_eq "global plans_dir expands ~ and <project>" "$TESTHOME/plans/$(basename "$REPO")" "$(field plans_dir "$(run)")"

echo 'plans_dir=./special-plans' > "$PROJ"
assert_eq "per-project relative plans_dir wins over global" "$REPO/special-plans" "$(field plans_dir "$(run)")"

echo 'plans_dir=/abs/other-plans' > "$PROJ"
assert_eq "per-project absolute plans_dir" "/abs/other-plans" "$(field plans_dir "$(run)")"

echo 'plans_dir=' > "$PROJ"
assert_eq "empty per-project value falls through" "$TESTHOME/plans/$(basename "$REPO")" "$(field plans_dir "$(run)")"

reset
printf 'plans_dir=   \n' > "$CFG/config"
assert_eq "whitespace-only global value falls through to default" "$REPO/_plans" "$(field plans_dir "$(run)")"

reset
assert_eq "non-git dir falls back to pwd" "$NONGIT/_plans" "$(field plans_dir "$(run "$NONGIT")")"

reset
echo './legacy-plans' > "$PROJ"
assert_eq "legacy per-project bare line is plans_dir" "$REPO/legacy-plans" "$(field plans_dir "$(run)")"

reset
echo '~/old/<project>' > "$CFG/plans-dir"
assert_eq "legacy ~/.plan-impl/plans-dir honored when config has no plans_dir" "$TESTHOME/old/$(basename "$REPO")" "$(field plans_dir "$(run)")"
echo 'plans_dir=~/new' > "$CFG/config"
assert_eq "config plans_dir beats legacy plans-dir file" "$TESTHOME/new" "$(field plans_dir "$(run)")"

reset
echo 'plans_dir=./rel' > "$PROJ"
assert_eq "relative paths resolve against repo root when run from a subdirectory" "$REPO/rel" "$(field plans_dir "$(run "$REPO/sub/deeper")")"

reset
printf '# a comment\n\n  plans_dir = ./first  \nplans_dir=./second   # trailing comment\nreview=annotate\n' > "$CFG/config"
OUT="$(run)"
assert_eq "comments, blank lines and whitespace ignored; last value wins" "$REPO/second" "$(field plans_dir "$OUT")"
assert_eq "review=annotate honored" "annotate" "$(field review "$OUT")"

reset
mkdir -p "$TESTHOME/refs"
echo custom > "$TESTHOME/refs/PHILOSOPHY.md"
echo 'references_dir=~/refs' > "$CFG/config"
OUT="$(run)"
assert_eq "references_dir doc present is used" "$TESTHOME/refs/PHILOSOPHY.md" "$(field reference.PHILOSOPHY.md "$OUT")"
assert_eq "references_dir missing doc falls back to plugin default" "$PLUGIN_REFS/TESTING_STRATEGY.md" "$(field reference.TESTING_STRATEGY.md "$OUT")"

reset
echo 'references_dir=./nope' > "$PROJ"
assert_eq "missing references_dir warns" "1" "$(count_lines warning "$(run)")"

reset
echo 'review=sometimes' > "$CFG/config"
OUT="$(run)"
assert_eq "invalid review value defaults to inbox" "inbox" "$(field review "$OUT")"
assert_eq "invalid review value warns" "1" "$(count_lines warning "$OUT")"

reset
echo 'colour=blue' > "$CFG/config"
assert_eq "unknown key warns" "1" "$(count_lines warning "$(run)")"

reset
mkdir -p "$REPO/philosophy"
echo custom > "$REPO/philosophy/PHILOSOPHY.md"
OUT="$(run)"
assert_eq "legacy philosophy dir is not used implicitly" "$PLUGIN_REFS/PHILOSOPHY.md" "$(field reference.PHILOSOPHY.md "$OUT")"
assert_eq "legacy philosophy dir emits a warning" "1" "$(count_lines warning "$OUT")"

reset
echo 'plans_dir=rel' > "$PROJ"
echo 'references_dir=refs' >> "$PROJ"
OUT="$(run "$REPO/sub")"
NONABS="$(printf '%s\n' "$OUT" | grep -E '^(repo_root|plans_dir|reference\.[A-Z_]+\.md)=' | grep -vE '^[^=]+=/' || true)"
assert_eq "all printed paths are absolute" "" "$NONABS"

reset
echo 'plans_dir=~/p#1   # trailing comment' > "$CFG/config"
assert_eq "hash inside a value is kept; only whitespace-hash starts a comment" "$TESTHOME/p#1" "$(field plans_dir "$(run)")"

reset
echo 'review=annotate' > "$CFG/config"
echo 'review=sometimes' > "$PROJ"
OUT="$(run)"
assert_eq "invalid per-project review falls back to the global value" "annotate" "$(field review "$OUT")"
assert_eq "invalid per-project review still warns" "1" "$(count_lines warning "$OUT")"

# Leaves the main checkout on its default branch with one commit; the worktree is on branch wt.
reset
( cd "$REPO" && git -c user.name=t -c user.email=t@t commit -q --allow-empty -m init && git worktree add -q -b wt "$WTBASE/feature-wt" )
WT="$(cd "$WTBASE/feature-wt" && pwd -P)"
echo 'plans_dir=~/plans/<project>' > "$PROJ"
echo 'review=annotate' >> "$PROJ"
OUT="$(run "$WT")"
assert_eq "worktree shares the main checkout's project key" "$KEY" "$(field project_key "$OUT")"
assert_eq "worktree uses the main checkout's per-project config" "annotate" "$(field review "$OUT")"
assert_eq "worktree <project> is the main checkout's name" "$TESTHOME/plans/$(basename "$REPO")" "$(field plans_dir "$OUT")"
echo 'plans_dir=./rel' > "$PROJ"
assert_eq "worktree relative paths resolve against the worktree's own root" "$WT/rel" "$(field plans_dir "$(run "$WT")")"
assert_eq "worktree repo_root is the worktree" "$WT" "$(field repo_root "$(run "$WT")")"

# Leaves no state behind: each repo lives in its own directory under KEYROOT.
KEYROOT="$(mktemp -d)"
KEYROOT="$(cd "$KEYROOT" && pwd -P)"
mkdir -p "$KEYROOT/a/b_c" "$KEYROOT/a_b/c" "$KEYROOT/x_y%z" "$KEYROOT/plain-repo"
for d in a/b_c a_b/c x_y%z plain-repo; do ( cd "$KEYROOT/$d" && git init -q ); done
K1="$(field project_key "$(run "$KEYROOT/a/b_c")")"
K2="$(field project_key "$(run "$KEYROOT/a_b/c")")"
assert_eq "paths differing only in _ and / get different keys" "different" "$([ "$K1" != "$K2" ] && echo different || echo same)"
K3="$(field project_key "$(run "$KEYROOT/x_y%z")")"
assert_eq "key ends with the encoded directory name" "x%5Fy%25z" "${K3##*_}"
K4="$(field project_key "$(run "$KEYROOT/plain-repo")")"
assert_eq "directory without _ or % maps / to _ only" "plain-repo" "${K4##*_}"
rm -rf "$KEYROOT"

finish
