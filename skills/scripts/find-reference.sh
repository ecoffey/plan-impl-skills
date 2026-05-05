#!/usr/bin/env bash
# Resolves the override cascade for a plan-impl reference file.
# Usage: find-reference.sh <FILENAME>
# Prints the resolved path to stdout. Exits 1 if not found.
FILENAME="${1:?Usage: find-reference.sh <FILENAME>}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PLUGIN_REFS="$SCRIPT_DIR/../references"

if [ -f "philosophy/$FILENAME" ]; then echo "philosophy/$FILENAME"; exit 0; fi
if [ -f "$HOME/.plan-impl/philosophy/$FILENAME" ]; then echo "$HOME/.plan-impl/philosophy/$FILENAME"; exit 0; fi
if [ -f "$PLUGIN_REFS/$FILENAME" ]; then echo "$PLUGIN_REFS/$FILENAME"; exit 0; fi
exit 1
