#!/usr/bin/env bash
# Detector for the mechanically-greppable subset of the spring-conventions Hard Rules. Report-only.
# Run from anywhere inside a Kotlin Spring Boot repository.
#
#   bash spring-lint.sh              # whole tree (src/main/kotlin + src/test/kotlin of every module)
#   bash spring-lint.sh a.kt b.kt    # only these files
#   → prints `path:line: [ID] message`, exits 1 if any, 2 if no Kotlin source file was scanned or
#     kotlin-conventions is not installed beside this skill
#
# It runs kotlin-conventions' kotlin-lint.sh with the rules of spring-rules.sh in place of the Kotlin ones,
# so file selection and the output format are the same. The rule inventory and
# each rule's blind spots are in the header of spring-rules.sh. Run kotlin-lint.sh as well: the Kotlin
# rules apply to the same files.
set -uo pipefail
here=$(cd "$(dirname "$0")" && pwd -P)
engine=$here/../../kotlin-conventions/scripts/kotlin-lint.sh
[ -f "$engine" ] || { echo "spring-lint: kotlin-conventions is not installed beside spring-conventions" >&2; exit 2; }
LINT_EXTRA=$here/spring-rules.sh LINT_ONLY_EXTRA=1 exec bash "$engine" "$@"
