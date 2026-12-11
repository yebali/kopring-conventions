#!/usr/bin/env bash
# Self-check for spring-lint.sh. Builds a throwaway git repo from fixtures/ (each fixtures/<module>/*.kt
# lands in <module>/src/main/kotlin/x/) and tree/ (copied as is, for the checks that read a path:
# controller/rest/), runs spring-lint.sh and kotlin-conventions' kotlin-lint.sh in it — the two cover the
# same files — and compares their hits with the `// HIT <ID>` markers in the fixtures.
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
K=$S/../../kotlin-conventions/scripts
hits() {  # tag-regex arg… → the hits of both lint scripts with that tag as sorted `path:line`
  local tag=$1; shift
  { bash "$K/kotlin-lint.sh" "$@"; bash "$S/spring-lint.sh" "$@"; } |
    grep -E "^[^ :]+:[0-9]+: \[($tag)\]" | cut -d: -f1,2 | LC_ALL=C sort | tr '\n' ' '
}

# KTS-10 with the same-file pair Spring adds: a configuration with its properties
for c in MailConfig; do
  check "KTS-10 $c" "$(marks KTS-10 $X/$c.kt)" "$(hits KTS-10 $X/$c.kt)"
done

# SVC-15 — Hangul in a thrown message, matched as UTF-8 bytes so GNU grep in C.UTF-8 does not drop it
check "SVC-15 KoreanMessage" "$(marks SVC-15 $X/KoreanMessage.kt)" "$(hits SVC-15 $X/KoreanMessage.kt)"

# one fixture per rule family — every `// HIT <ID>` line is a hit and every other line is clean
for c in BeanRules PlainService Auditor PaymentService Product FooProperties BarProperties OrderRepository OrderController MemberController \
    CustomOrderRepositoryImpl \
    controller/rest/GetOrderResponse; do
  check "lint $c" "$(marks "$ANY" $X/$c.kt)" "$(hits "$ANY" $X/$c.kt)"
done

check "from a module dir, relative paths" "$(marks PER-13 $X/PagedKept.kt)" \
  "$(cd m && hits "$ANY" src/main/kotlin/x/PagedKept.kt)"
check "whole tree: hits = markers" \
  "$(find m -name '*.kt' -exec grep -nE "// HIT $ANY\$" {} /dev/null \; | cut -d: -f1,2 | LC_ALL=C sort | tr '\n' ' ')" \
  "$(hits "$ANY")"
check "spring-lint reports no Kotlin rule" "" "$(bash "$S/spring-lint.sh" | grep -E '\[KT[SDRT]-[0-9]+\]')"

exit "$fail"
