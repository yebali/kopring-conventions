#!/usr/bin/env bash
# Detector for the mechanically-greppable subset of the kotlin-conventions Hard Rules.
# Report-only — no fix mode. Run from anywhere inside a Kotlin repository.
#
#   bash kotlin-lint.sh              # whole tree (src/main/kotlin + src/test/kotlin of every module)
#   bash kotlin-lint.sh a.kt b.kt    # only these files (main/test decided by their path; relative to the
#                                    # current directory or absolute — hits are reported relative to the repo root)
#   → prints `path:line: [ID] message`, exits 1 if any, 2 if no Kotlin source file was scanned
#
#   BASE_PACKAGE=com.acme bash kotlin-lint.sh   # root package for the KTS-1 FQN check;
#                                               # default: first two segments of the first `package` line
#
# A framework skill adds its rules through LINT_EXTRA: a file this script sources after its own checks, with
# the helpers `g`, `fmt` and `ann` and the file lists $MAIN, $TEST and $SRC in scope. LINT_ONLY_EXTRA=1 skips
# the checks below, so the framework's script reports only its own rules (spring-lint.sh works this way).
#
# Implemented rules (scope · blind spots):
#   KTR-6  LoggerFactory, KotlinLogging.logger (main). Not flagged: the file defining the `Logger` base
#       class, and the form `private val log = KotlinLogging.logger {}` (agent-judged).
#   KTS-1  FQN in code — `$BASE_PACKAGE.` dotted path ending in an uppercase identifier on
#       non-import/non-package lines (main + test). Excluded: comment lines and occurrences preceded
#       by a quote/backtick/bracket (KDoc cross-refs, @MethodSource strings). Blind spot: FQNs of
#       other packages (java.util.UUID …).
#   KTS-4  `!!` (main + test). Blind spot: `!!` inside a string or comment false-positives.
#   KTS-5  @Suppress("UNCHECKED_CAST") (main + test).
#   KTS-10 2+ top-level types in one file — column-0 `class` (any modifier) / `object` / `interface` (main + test),
#       reported at the second declaration. A shared file is judged by declaration shape: a sealed type whose
#       other types list it among their supertypes, a
#       @Configuration with only @ConfigurationProperties classes, one `object` with only `enum class`es
#       (`fun main` is no type, so the @SpringBootApplication pair needs no check). Blind spots: whether
#       the @Configuration really binds the properties class, a deeper sealed level (a subtype of a subtype is
#       a hit), a supertype on a line after the header that does not follow a trailing comma, annotations
#       separated from the declaration by a comment or blank line, a declaration inside a raw string.
#   KTS-12 history word in a comment (기존에는 · 예전에는 · 이전에는 · 바뀌었다 · 옮겼다 · 대체했다) (main + test).
#       A rationale written without one of these words stays agent-judged.
#   KTR-2 ZoneId.systemDefault() (main).
#   KTR-8 `$command` / `$request` / `$properties` interpolated whole into a logger line (main).
#   KTR-5 no-argument `ZonedDateTime/OffsetDateTime/LocalDateTime/LocalDate/Instant.now()` (main).
#   KTT-2  a backtick class name with Hangul (test).
#   KTT-3  @DisplayName; a backtick `fun` name with Hangul; a @Test / @ParameterizedTest `fun` with a
#       plain name (test).
#   KTT-4 stdlib `assert(` and JUnit/kotlin.test assertEquals/assertTrue/assertFalse/assertNull/
#       assertNotNull/assertThrows (test).
#   KTT-6 `relaxed = true` (test).
#   KTT-7 Files.createTempDirectory / createTempFile without a parent directory, deleteOnExit( (test).
#       Blind spot: a prefix passed as a variable.
#
# Stays agent-judged (deliberately not here): KTS-6 lambda layout, KTR-4 unit-suffixed constants (an
# annotation argument must be a number), everything else in the Hard Rules tables. KTS-7 has its own
# script, blank-line-before-return.sh. KTS-10 also accepts the same-file pairs a framework skill adds
# (an entity with its id class, a configuration with the properties class it binds).
set -uo pipefail
# grep under an installed UTF-8 locale so the [가-힣] range does not match other multibyte characters
for loc in C.UTF-8 C.utf8 en_US.UTF-8 en_US.utf8; do
  if locale -a 2>/dev/null | grep -qx "$loc"; then export LC_ALL=$loc; break; fi
done

ALL=$(mktemp) MAIN=$(mktemp) TEST=$(mktemp) SRC=$(mktemp) REPO_IMPL=$(mktemp) SVC=$(mktemp) OUT=$(mktemp)
REST=$(mktemp) REPO=$(mktemp) PROPS=$(mktemp) SVCBEAN=$(mktemp)
trap 'rm -f "$ALL" "$MAIN" "$TEST" "$SRC" "$REPO_IMPL" "$SVC" "$OUT" "$REST" "$REPO" "$PROPS" "$SVCBEAN"' EXIT

ROOT=$(git rev-parse --show-toplevel 2>/dev/null || pwd -P)
# every argument becomes a ROOT-relative path, whatever the current directory
for f in "$@"; do
  case "$f" in *.kt) [ -f "$f" ] || continue ;; *) continue ;; esac
  case "$f" in */*) d=${f%/*} ;; *) d=. ;; esac
  f=$(cd "$d" && pwd -P)/${f##*/}
  printf '%s\n' "${f#"$ROOT"/}"
done > "$ALL"
cd "$ROOT" || exit 2
if [ "$#" -eq 0 ]; then
  find . -name '*.kt' -not -path '*/build/*' \( -path '*/src/main/kotlin/*' -o -path '*/src/test/kotlin/*' \) |
      sed 's#^\./##' | sort > "$ALL"
fi
grep -E '(^|/)src/main/kotlin/' "$ALL" > "$MAIN"
grep -E '(^|/)src/test/kotlin/' "$ALL" > "$TEST"
cat "$MAIN" "$TEST" > "$SRC"
if [ ! -s "$SRC" ]; then
  echo "kotlin-lint: no Kotlin source file under src/main/kotlin or src/test/kotlin was scanned" >&2
  exit 2
fi

g() { [ -s "$1" ] && tr '\n' '\0' < "$1" | xargs -0 grep -nHE "$2"; }   # file-list, pattern → file:line:content
# UTF-8 byte pattern of a Hangul syllable (U+AC00–U+D7A3), for grep under the C locale. GNU grep 3.11 rejects
# the [가-힣] range under C.UTF-8 with "Invalid collation character", and the check would silently drop out
HANGUL=$(printf '(\352[\260-\277]|[\353\354][\200-\277]|\355[\200-\236])')
fmt() { awk -v m="$1" -F: '{print $1 ":" $2 ": " m}' >> "$OUT"; }

ANNOT_END='(\(|[[:space:]]|$)'                               # annotation not a prefix of a longer one

# Annotation-driven checks: a declaration is judged with the annotations right above it and on its own line.
# `a` collects those annotation lines (a multi-line argument list included); any other line clears it.
# ANN_TOP and ANN_MAIN are the main-source rules a LINT_EXTRA file supplies before it calls `ann "$MAIN" main`.
ANN_HEAD='  function hit(id, msg) { print FILENAME ":" FNR ": [" id "] " msg }
  function parens(s,   u, o, c) { u = s; o = gsub(/\(/, "", u); u = s; c = gsub(/\)/, "", u); return o - c }
  FNR == 1 { a = ""; depth = 0; bean = 0 }
'
ANN_MID='  {
    t = $0; gsub(/"[^"]*"/, "\"\"", t); sub(/[[:space:]]*\/\/.*$/, "", t)
    if (depth > 0) { a = a " " t; depth += parens(t); next }
    full = a " " t
    if (t ~ /^[[:space:]]*@/ && t !~ /(^|[[:space:])])(fun|class|interface|object|val|var)[[:space:]]/) {
      a = full; depth = parens(t); if (depth < 0) depth = 0
      next
    }
    if (mode == "main") {
'
ANN_TAIL='    } else if (full ~ /@(Test|ParameterizedTest|RepeatedTest|TestFactory)([^A-Za-z0-9_]|$)/ && t ~ /(^|[[:space:]])fun[[:space:]]+[A-Za-z_]/)
      hit("KTT-3", "test method without a backtick name — an English sentence in backticks")
    a = ""
  }
'
ann() { [ -s "$1" ] && tr '\n' '\0' < "$1" | xargs -0 awk -v mode="$2" "$ANN_HEAD${ANN_TOP:-}$ANN_MID${ANN_MAIN:-}$ANN_TAIL" >> "$OUT"; }

if [ -z "${LINT_ONLY_EXTRA:-}" ]; then
g "$SRC" '!!'                             | fmt '[KTS-4] !! forbidden — use requireNotNull(x) { "<context>" }'
g "$SRC" '@Suppress\("UNCHECKED_CAST"\)'  | fmt '[KTS-5] UNCHECKED_CAST suppress forbidden — use type-safe expressions'
g "$MAIN" 'ZoneId\.systemDefault\(\)'     | fmt '[KTR-2] ZoneId.systemDefault() forbidden — use the application time zone'
g "$MAIN" '(ZonedDateTime|OffsetDateTime|LocalDateTime|LocalDate|Instant)\.now\(\)' | fmt '[KTR-5] no-argument now() — read the time from the injected Clock'
g "$MAIN" '(logger|log)\.(debug|info|warn|error).*(\$\{(command|request|properties)\}|\$(command|request|properties)([^A-Za-z0-9_]|$))' |
    fmt '[KTR-8] whole command/request/properties object in a log line — list the fields the message needs'
BASE_PACKAGE=${BASE_PACKAGE:-}
if [ -z "$BASE_PACKAGE" ]; then
  BASE_PACKAGE=$(tr '\n' '\0' < "$SRC" | xargs -0 grep -h -m1 '^package ' 2>/dev/null | head -1 |
      sed -E 's/^package[[:space:]]+([A-Za-z0-9_]+(\.[A-Za-z0-9_]+)?).*/\1/')
fi
if [ -n "$BASE_PACKAGE" ]; then
  BP=$(printf '%s' "$BASE_PACKAGE" | sed 's/\./\\./g')
  g "$SRC" "$BP\.([a-z][A-Za-z0-9]*\.)+[A-Z][A-Za-z0-9]*" |
      grep -vE ':[0-9]+:[[:space:]]*(import|package)[[:space:]]' |
      grep -vE ':[0-9]+:[[:space:]]*(\*|//|/\*)' |
      grep -vE "[\"\`\\[]$BP" |
      fmt '[KTS-1] FQN in code — use an import statement'
fi

LOGGER_BASE=$(g "$MAIN" '^(abstract |open )?class Logger([^A-Za-z0-9_]|$)' | cut -d: -f1 | sort -u)
g "$MAIN" 'LoggerFactory|KotlinLogging\.logger' |
    grep -vE ':[0-9]+:[[:space:]]*private val log = KotlinLogging\.logger' |
    { if [ -n "$LOGGER_BASE" ]; then grep -vF "$LOGGER_BASE"; else cat; fi; } |
    fmt '[KTR-6] use the project logger idiom (inherited `logger`) — never LoggerFactory or a per-class KotlinLogging.logger'
HIST='(//|/\*\*|^[[:space:]]*\*).*(기존에는|예전에는|이전에는|바뀌었다|옮겼다|대체했다)'
g "$SRC" "$HIST" | fmt '[KTS-12] comment states history — current state only; history goes to the commit body'

# KTS-10: one awk pass over every source (BSD awk has no ENDFILE, so a file is judged when the next starts).
# Per type: its annotations (the `@` lines right above plus inline ones), its kind (`sealed interface`,
# `enum class` …), and its header up to the end of the primary constructor and supertype list.
tr '\n' '\0' < "$SRC" | xargs -0 awk '
  function supers(h,   n, k, part, out) {                 # " A B " — simple names of the supertypes
    while (gsub(/\([^()]*\)/, "", h)) ;
    sub(/\{.*/, "", h)
    while (gsub(/<[^<>]*>/, "", h)) ;
    if (!index(h, ":")) return " "
    h = substr(h, index(h, ":") + 1); sub(/ where .*/, "", h)
    n = split(h, part, ","); out = " "
    for (k = 1; k <= n; k++) { sub(/ by .*/, "", part[k]); gsub(/ /, "", part[k]); sub(/.*\./, "", part[k]); out = out part[k] " " }
    return out
  }
  function pairs(i, j) {                                  # may type j share a file with anchor type i?
    return (kind[i] ~ /sealed/ && index(supers(hdr[j]), " " name[i] " ")) ||
      (ann[i] ~ /@Configuration([^A-Za-z0-9_]|$)/ && ann[j] ~ /@ConfigurationProperties([^A-Za-z0-9_]|$)/) ||
      (kind[i] ~ /(^| )object $/ && kind[j] ~ /(^| )enum class $/)
  }
  function flush(   i, j, ok, names) {
    if (nt < 2) return
    for (i = 1; i <= nt; i++) {
      ok = 1
      for (j = 1; j <= nt; j++) if (j != i && !pairs(i, j)) ok = 0
      if (ok) return
    }
    names = name[1]; for (i = 2; i <= nt; i++) names = names ", " name[i]
    print f ":" at[2] ": [KTS-10] " nt " top-level types (" names ")"
  }
  FNR == 1 { if (NR > 1) flush(); f = FILENAME; nt = 0; a = ""; cont = 0 }
  cont && /^[ )]/ {                                       # the rest of a multi-line declaration header
    hdr[nt] = hdr[nt] " " $0
    depth += gsub(/\(/, "(") - gsub(/\)/, ")"); cont = depth > 0 || /,[ ]*$/
    next
  }
  { cont = 0 }
  /^(@[A-Za-z0-9_.]+(\([^)]*\))? +)*((public|internal|private|protected|abstract|open|final|sealed|data|enum|annotation|value|inline|inner|expect|actual|fun|external) +)*(class|interface|object) +[A-Za-z_]/ {
    s = $0; sub(/^(@[A-Za-z0-9_.]+(\([^)]*\))? +)*/, "", s)
    match(s, /(class|interface|object) +[A-Za-z_][A-Za-z0-9_]*/)
    nm = substr(s, RSTART, RLENGTH); sub(/.* /, "", nm)
    nt++; at[nt] = FNR; name[nt] = nm; ann[nt] = a " " $0; a = ""
    kind[nt] = substr(s, 1, RSTART + RLENGTH - 1 - length(nm)); hdr[nt] = substr(s, RSTART + RLENGTH)
    depth = gsub(/\(/, "(") - gsub(/\)/, ")"); cont = depth > 0 || /,[ ]*$/
    next
  }
  /^@/ || (a != "" && /^[ )]/) { a = a " " $0; next }     # an annotation, or the arguments of a multi-line one
  { a = "" }
  END { flush() }
' >> "$OUT"

g "$TEST" '@DisplayName'                  | fmt '[KTT-3] @DisplayName forbidden — the backtick method name carries the description'
g "$TEST" '(^|[^.A-Za-z])(assert|assertEquals|assertTrue|assertFalse|assertNull|assertNotNull|assertThrows)\(' |
    fmt '[KTT-4] non-AssertJ assertion forbidden — AssertJ assertThat shows actual vs expected'
g "$TEST" 'relaxed[[:space:]]*=[[:space:]]*true' | fmt '[KTT-6] relaxed mock forbidden — strict mocks, relaxUnitFun = true only'
g "$TEST" 'Files\.createTemp(Directory|File)\(("|null)|deleteOnExit\(' | fmt '[KTT-7] hand-made temporary file — use @TempDir'
LC_ALL=C g "$TEST" "fun \`[^\`]*$HANGUL"   | fmt '[KTT-3] Korean test name — an English sentence in backticks'
LC_ALL=C g "$TEST" "class \`[^\`]*$HANGUL" | fmt '[KTT-2] Korean @Nested class name — an English phrase in backticks'
ann "$TEST" test
fi

# shellcheck disable=SC1090
for extra in ${LINT_EXTRA:-}; do . "$extra"; done

total=$(wc -l < "$OUT" | tr -d ' ')
[ -s "$OUT" ] && sort -t: -k1,1 -k2,2n "$OUT"
echo "---"
echo "total: $total"
[ "$total" -gt 0 ] && exit 1
exit 0
