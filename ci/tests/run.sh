#!/usr/bin/env bash
# Runs every test-*.sh in this directory; each defines test_* functions.
set -uo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
fail=0
for f in "$here"/test-*.sh; do
  names=$(grep -oE '^test_[a-z0-9_]+' "$f")
  for n in $names; do
    if out=$(bash -c 'source "$1"; "$2"' _ "$f" "$n" 2>&1); then
      echo "PASS $n"
    else
      echo "FAIL $n"
      printf '%s\n' "$out" | sed 's/^/    /'
      fail=1
    fi
  done
done
exit "$fail"
