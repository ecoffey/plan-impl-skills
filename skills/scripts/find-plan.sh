#!/usr/bin/env bash
# Resolves a plan pair. Usage: find-plan.sh [slug | path-to-a-plan-file]
# Prints slug=, high_level=, impl= (absolute paths; empty when absent). Always exits 0.
# Plan files are <YYYY-MM-DD-HHmm>-<slug>-high-level.md and <YYYY-MM-DD-HHmm>-<slug>-impl.md.
# The two files of a pair share a slug, not a timestamp. "Latest" means the last high-level
# file by timestamp prefix; other files in the plans dir (verify, audits) are ignored.
set -u
shopt -s nullglob

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
TS='[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]-[0-9][0-9][0-9][0-9]'
ARG="${1:-}"

slug_of() {
  local b
  b="$(basename "$1")"
  b="${b#????-??-??-????-}"
  b="${b%-high-level.md}"
  b="${b%-impl.md}"
  printf '%s' "$b"
}

# last_match DIR SUFFIX: lexicographically last file matching <TS>-SUFFIX, or nothing.
last_match() {
  local f last=""
  for f in "$1"/$TS-$2; do last="$f"; done
  printf '%s' "$last"
}

if [ -n "$ARG" ] && [ -f "$ARG" ]; then
  dir="$(cd "$(dirname "$ARG")" && pwd -P)"
  slug="$(slug_of "$ARG")"
else
  dir="$(bash "$SCRIPT_DIR/plan-impl-config.sh" | sed -n 's/^plans_dir=//p')"
  if [ -n "$ARG" ]; then
    slug="$ARG"
  else
    latest="$(last_match "$dir" '*-high-level.md')"
    slug=""
    [ -n "$latest" ] && slug="$(slug_of "$latest")"
  fi
fi

high=""
impl=""
if [ -n "$slug" ] && [ -d "$dir" ]; then
  high="$(last_match "$dir" "$slug-high-level.md")"
  impl="$(last_match "$dir" "$slug-impl.md")"
fi

printf 'slug=%s\nhigh_level=%s\nimpl=%s\n' "$slug" "$high" "$impl"
