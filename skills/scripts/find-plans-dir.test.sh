#!/usr/bin/env bash
set -u
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCRIPT="$SCRIPT_DIR/find-plans-dir.sh"

PASS=0
FAIL=0

assert_eq() {
  local desc="$1" expected="$2" actual="$3"
  if [ "$expected" = "$actual" ]; then
    PASS=$((PASS+1)); echo "PASS: $desc"
  else
    FAIL=$((FAIL+1)); echo "FAIL: $desc"; echo "  expected: $expected"; echo "  actual:   $actual"
  fi
}

TESTHOME="$(mktemp -d)"
REPO="$(mktemp -d)"
NONGIT="$(mktemp -d)"
trap 'rm -rf "$TESTHOME" "$REPO" "$NONGIT"' EXIT

( cd "$REPO" && git init -q )
REPO="$(cd "$REPO" && git rev-parse --show-toplevel)"
NONGIT="$(cd "$NONGIT" && pwd -P)"
SANITIZED="$(printf '%s' "$REPO" | tr '/' '_')"

OUT="$(cd "$REPO" && HOME="$TESTHOME" bash "$SCRIPT")"
assert_eq "no override files" "$REPO/_plans" "$OUT"

mkdir -p "$TESTHOME/.plan-impl"
TESTHOME="$(cd "$TESTHOME" && pwd -P)"
echo '~/plans/<project>' > "$TESTHOME/.plan-impl/plans-dir"
OUT="$(cd "$REPO" && HOME="$TESTHOME" bash "$SCRIPT")"
assert_eq "global template expands ~ and <project>" "$TESTHOME/plans/$(basename "$REPO")" "$OUT"

mkdir -p "$TESTHOME/.plan-impl/projects"
echo './special-plans' > "$TESTHOME/.plan-impl/projects/$SANITIZED"
OUT="$(cd "$REPO" && HOME="$TESTHOME" bash "$SCRIPT")"
assert_eq "per-project relative override wins over global template" "$REPO/special-plans" "$OUT"

echo '/abs/other-plans' > "$TESTHOME/.plan-impl/projects/$SANITIZED"
OUT="$(cd "$REPO" && HOME="$TESTHOME" bash "$SCRIPT")"
assert_eq "per-project absolute override" "/abs/other-plans" "$OUT"

echo '' > "$TESTHOME/.plan-impl/projects/$SANITIZED"
OUT="$(cd "$REPO" && HOME="$TESTHOME" bash "$SCRIPT")"
assert_eq "empty per-project override falls through" "$TESTHOME/plans/$(basename "$REPO")" "$OUT"

rm -f "$TESTHOME/.plan-impl/projects/$SANITIZED"
printf '   \n' > "$TESTHOME/.plan-impl/plans-dir"
OUT="$(cd "$REPO" && HOME="$TESTHOME" bash "$SCRIPT")"
assert_eq "whitespace-only global template falls through to default" "$REPO/_plans" "$OUT"

rm -f "$TESTHOME/.plan-impl/plans-dir"
OUT="$(cd "$NONGIT" && HOME="$TESTHOME" bash "$SCRIPT")"
assert_eq "non-git dir falls back to pwd" "$NONGIT/_plans" "$OUT"

echo
echo "Passed: $PASS, Failed: $FAIL"
[ "$FAIL" -eq 0 ]
