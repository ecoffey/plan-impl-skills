#!/usr/bin/env bash
set -u
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
SCRIPT="$SCRIPT_DIR/find-plan.sh"
. "$SCRIPT_DIR/test-lib.sh"

TESTHOME="$(mktemp -d)"
REPO="$(mktemp -d)"
trap 'rm -rf "$TESTHOME" "$REPO"' EXIT
( cd "$REPO" && git init -q )
REPO="$(cd "$REPO" && git rev-parse --show-toplevel)"
P="$REPO/_plans"

run() { (cd "$REPO" && HOME="$TESTHOME" bash "$SCRIPT" "$@"); }

OUT="$(run)"
assert_eq "missing plans dir prints empty values: slug" "" "$(field slug "$OUT")"
assert_eq "missing plans dir prints empty values: high_level" "" "$(field high_level "$OUT")"

mkdir -p "$P"
touch "$P/2026-01-02-1000-beta-high-level.md"
touch "$P/2026-01-02-1100-beta-impl.md"
touch "$P/2026-01-01-0900-alpha-high-level.md"
# alpha is older by name but newest by mtime: name must win
sleep 1; touch "$P/2026-01-01-0900-alpha-high-level.md"
OUT="$(run)"
assert_eq "latest pair chosen by timestamp prefix, not mtime: slug" "beta" "$(field slug "$OUT")"
assert_eq "latest pair: high_level" "$P/2026-01-02-1000-beta-high-level.md" "$(field high_level "$OUT")"
assert_eq "latest pair: impl with a different timestamp" "$P/2026-01-02-1100-beta-impl.md" "$(field impl "$OUT")"

touch "$P/2026-01-03-1200-beta-verify.md" "$P/2026-01-03-1300-whole-philosophy-audit.md"
assert_eq "verify and philosophy-audit files are ignored" "beta" "$(field slug "$(run)")"

OUT="$(run alpha)"
assert_eq "slug argument selects matching pair" "$P/2026-01-01-0900-alpha-high-level.md" "$(field high_level "$OUT")"
assert_eq "high-level without impl prints empty impl" "" "$(field impl "$OUT")"

touch "$P/2026-01-04-0900-alpha-beta-high-level.md"
assert_eq "slug that prefixes another slug matches exactly" "$P/2026-01-01-0900-alpha-high-level.md" "$(field high_level "$(run alpha)")"

OUT="$(run "$P/2026-01-02-1100-beta-impl.md")"
assert_eq "path to impl file finds its high-level sibling" "$P/2026-01-02-1000-beta-high-level.md" "$(field high_level "$OUT")"

finish
