#!/usr/bin/env bash
# Self-check for kotlin-lint.sh and blank-line-before-return.sh. Builds a throwaway git repo from fixtures/
# (each fixtures/<module>/*.kt lands in <module>/src/main/kotlin/x/) and tree/ (copied as is, for src/test/),
# runs the scripts in it and compares their hits with the `// HIT <ID>` markers in the fixtures.
# Prints PASS/FAIL per case; exits 1 on any failure.
#
#   bash scripts/tests/run.sh
set -uo pipefail
HERE=$(cd "$(dirname "$0")" && pwd -P)
S=${HERE%/*}
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
cd "$T" || exit 1

for dir in "$HERE"/fixtures/*/; do
  m=${dir%/}; m=${m##*/}
  mkdir -p "$m/src/main/kotlin/x" && cp "$dir"*.kt "$m/src/main/kotlin/x/"
done
cp -R "$HERE/tree/." .
commit() { git -c user.name=t -c user.email=t@t -c commit.gpgsign=false -c core.hooksPath=/dev/null commit -qm "$1"; }
git init -q && git symbolic-ref HEAD refs/heads/main && git add -A && commit base

X=m/src/main/kotlin/x
ANY='[A-Z]+-[0-9]+'
fail=0
check() {  # name expected actual
  if [ "$2" = "$3" ]; then echo "PASS  $1"; else printf 'FAIL  %s
  expected: %s
  actual:   %s
' "$1" "$2" "$3"; fail=1; fi
}
marks() {  # tag-regex file… → the `// HIT <tag>` markers as sorted `path:line`
  local tag=$1; shift
  grep -nE "// HIT ($tag)\$" "$@" /dev/null | cut -d: -f1,2 | LC_ALL=C sort | tr '
' ' '
}
hits() {  # tag-regex script arg… → the script's hits with that tag as sorted `path:line` (KTS-7 hits carry no tag)
  local tag=$1; shift
  bash "$S/$1" "${@:2}" | grep -E "^[^ :]+:[0-9]+(: \[($tag)\]|\$)" | cut -d: -f1,2 | LC_ALL=C sort | tr '\n' ' '
}

# KTS-7, run from the module directory with relative paths — hits are reported from the repo root
for c in EarlyReturnInIf WhenBranchReturn FinalReturn MultiLineSignature MultiLineReturn; do
  check "KTS-7 $c" "$(marks KTS-7 $X/$c.kt)" "$(cd m && hits KTS-7 blank-line-before-return.sh src/main/kotlin/x/$c.kt)"
done
bash "$S/blank-line-before-return.sh" --fix $X/*.kt >/dev/null
check "KTS-7 --fix inserts one line per hit only" "1 0 $X/FinalReturn.kt 1 0 $X/MultiLineSignature.kt " "$(git diff --numstat | tr '\t\n' '  ')"
git checkout -q -- .

# KTS-10
for c in TwoClasses SealedResult TextFormat; do
  check "KTS-10 $c" "$(marks KTS-10 $X/$c.kt)" "$(hits KTS-10 kotlin-lint.sh $X/$c.kt)"
done
check "KTS-10 message" "$(marks KTS-10 $X/TwoClasses.kt | tr -d ' '): [KTS-10] 2 top-level types (Foo, Bar)" \
  "$(bash "$S/kotlin-lint.sh" $X/TwoClasses.kt | grep KTS-10)"

check "lint test sources" "$(marks "$ANY" m/src/test/kotlin/x/OrderServiceTest.kt)" "$(hits "$ANY" kotlin-lint.sh m/src/test/kotlin/x/OrderServiceTest.kt)"

# every marker but KTS-7's, which belongs to blank-line-before-return.sh
check "whole tree: kotlin-lint hits = markers" \
  "$(find m -name '*.kt' -exec grep -nE "// HIT $ANY\$" {} /dev/null \; | grep -v 'HIT KTS-7$' | cut -d: -f1,2 | LC_ALL=C sort | tr '\n' ' ')" \
  "$(hits "$ANY" kotlin-lint.sh)"
check "whole tree: KTS-7 hits = markers" "$(marks KTS-7 $X/*.kt)" "$(hits KTS-7 blank-line-before-return.sh)"
check "no rule of a framework skill is reported" "" "$(bash "$S/kotlin-lint.sh" | grep -E '\[' | grep -vE '\[KT[SDRT]-[0-9]+\]')"

exit "$fail"
