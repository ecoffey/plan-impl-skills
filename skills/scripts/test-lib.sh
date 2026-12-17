# Shared helpers for the *.test.sh scripts. Source it; do not run it.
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

# field KEY OUTPUT: the value of the first KEY= line in OUTPUT.
field() { printf '%s\n' "$2" | sed -n "s/^$1=//p" | head -n1; }

# count_lines KEY OUTPUT: how many KEY= lines OUTPUT has.
count_lines() { printf '%s\n' "$2" | grep -c "^$1=" || true; }

finish() {
  echo
  echo "Passed: $PASS, Failed: $FAIL"
  [ "$FAIL" -eq 0 ]
}
