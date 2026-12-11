#!/usr/bin/env bash
# Self-check for changed-files.sh. Builds a throwaway git repo; needs git only.
# Prints PASS/FAIL per case; exits 1 on any failure.
#
#   bash scripts/tests/run.sh
set -uo pipefail
S=$(cd "$(dirname "$0")/.." && pwd -P)
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
cd "$T" || exit 1
commit() { git -c user.name=t -c user.email=t@t -c commit.gpgsign=false -c core.hooksPath=/dev/null commit -qm "$1"; }
fail=0
check() {  # name expected actual
  if [ "$2" = "$3" ]; then echo "PASS  $1"; else printf 'FAIL  %s\n  expected: %s\n  actual:   %s\n' "$1" "$2" "$3"; fail=1; fi
}
list() { bash "$S/changed-files.sh" "$@" 2>/dev/null | tr '\n' ' '; }

mkdir -p a && echo 1 > a/Base.kt && echo 1 > a/base.go
git init -q && git symbolic-ref HEAD refs/heads/main && git add -A && commit base
git checkout -q -b feature
echo 1 > a/Committed.kt && git add -A && commit feature
echo 1 > a/New.kt; echo 1 > a/new.go; echo 2 >> a/Base.kt; echo '# a' > a/README.md

check "branch: committed, modified and untracked, by pattern" "a/Base.kt a/Committed.kt a/New.kt " "$(list '\.kt$')"
check "branch: another pattern" "a/new.go " "$(list '\.go$')"
check "branch: base on stderr" "base: main" "$(bash "$S/changed-files.sh" '\.kt$' 2>&1 >/dev/null)"
check "--all: every matching file" "a/Base.kt a/Committed.kt a/New.kt " "$(list --all '\.kt$')"
check "--all: no base line" "" "$(bash "$S/changed-files.sh" --all '\.kt$' 2>&1 >/dev/null)"
bash "$S/changed-files.sh" >/dev/null 2>&1; check "missing pattern exits 2" "2" "$?"

exit "$fail"
