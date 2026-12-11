# shellcheck shell=bash
# The spring-conventions rules of the lint, sourced by kotlin-lint.sh through LINT_EXTRA (spring-lint.sh
# sets it). Not run on its own: it uses that script's helpers `g`, `fmt` and `ann` and its file lists.
#
# Implemented rules (scope · blind spots):
#   ARC-6 Executors.new* (main).
#   ARC-7 a retry predicate defaulting to `{ true }` (main).
#   ARC-9 in a file with a column-0 bean stereotype: a member `private|protected|internal var`, or such a
#       `val` initialised with a plain mutable collection, unless @Volatile (main). Not flagged: a
#       `lateinit var` (the lifecycle handle the rule allows). Blind spots: a public `var`, a prototype- or
#       request-scoped bean, a meta-annotated stereotype.
#   SVC-9  `fun validate*` (main; an `override` is skipped).
#   SVC-15 Hangul inside a thrown message — `throw X(…)`, `requireValid`, `require`, `check`, `requireNotNull`,
#       `checkNotNull`, `error(` not called on a receiver (main). Blind spot: a message built on a later line.
#   SVC-17 direct throw of a generic/base exception (main, `*Service.kt` and `service/command/` only).
#       Blind spot: generics thrown from a lambda (`orElseThrow { NoSuchElementException(…) }`).
#   SVC-24 @Lazy (main).
#   SVC-28 `.constraintName` — Hibernate's message-parsed constraint name (main).
#   SVC-39 `fallbackExecution = true` on an AFTER_ROLLBACK/AFTER_COMPLETION listener, or an AFTER_COMMIT/
#       BEFORE_COMMIT listener without it (main). Blind spot: an annotation whose arguments span lines.
#   TX-1   a file with a class-level @Service but no class-level @Transactional, reported at @Service; a
#       class-level @Transactional in a file without @Service, reported at @Transactional (main). Blind spot: a
#       module without transactions, whose entry-point @Service is reported.
#   TX-5   a `val …: *Client` in a file with a class-level @Service (main). Blind spot: an outbound bean
#       whose type does not end in Client (a remote *Reader, a mail sender).
#   TX-4  @Transactional / @Async / @Retryable / @Cacheable / @CacheEvict / @CachePut on a `private fun` (main).
#       Blind spot: self-invocation of a public method stays agent-judged.
#   CTL-2  @RequestMapping("…") whose path does not start with /api/v<N> (main). Blind spots: the
#       `value = […]` form, and a controller mapped only at method level.
#   CTL-3  `required = false` (main).
#   CTL-6  `import ….entity.…` in a file under controller/rest/ (main).
#   CTL-10 @Operation( / @Tag( (main).
#   CTL-14 Include.NON_NULL (main).
#   CTL-16 Bean Validation — `import jakarta.validation` / `import javax.validation`, `@Validated` (main).
#   CTL-20 @ResponseStatus other than NO_CONTENT (main).
#   CTL-21 @PatchMapping (main).
#   PER-1  @Query / @Modifying (main).
#   PER-2  stereotype on Custom*RepositoryImpl (main).
#   PER-3  @Transactional on Custom*RepositoryImpl (main).
#   PER-8  a bulk delete named `deleteAllBy*` in Custom*RepositoryImpl; `fun get*` other than Spring Data's
#       own `getReferenceById` in *Repository.kt / *RepositoryImpl.kt (main).
#   PER-13 PageImpl( (main).
#   PER-20 @Column(… unique = true …) (main).
#   PER-21 @ManyToOne without FetchType.LAZY (main). Blind spot: an annotation whose arguments span lines.
#   PER-22 @Enumerated without EnumType.STRING on the same line (main).
#   PER-35 @SQLRestriction / @SQLDelete / @Where( / @SoftDelete (main).
#   PER-29 `data class` annotated @Entity / @Embeddable / @MappedSuperclass (main).
#   PER-17 `.between(` on a path named *At / *Date / *Time / *Timestamp (main).
#   PER-12 `fun findAllBy*` in *Repository.kt / *RepositoryImpl.kt (main). Blind spot: a Redis repository's
#       derived list read is reported.
#   PER-9 `Optional<`, `.orElseThrow`, `.orElseGet(`, `findById(…).get()/.isPresent/.isEmpty/.orElse(`
#       (main; an `override fun` signature is skipped). `getReferenceById` stays agent-judged.
#   CFG-9 a Kotlin default on a constructor property in *Properties.kt (main). Blind spot: a properties
#       class declared in its @Configuration's file.
#   TST-24 restoreSharedDoubles (test).
#   TST-3 @DirtiesContext / @TestPropertySource / @ActiveProfiles / @WebMvcTest / @DataJpaTest outside
#       *TestSupport.kt (test). Blind spot: the migration guard test of
#       COV-7 is reported.
#
# Stays agent-judged (deliberately not here): Thread.sleep in tests (TST-26 tolerates createdAt spacing),
# ARC-1 package names (a shared module may own an `api` package), PER-10 `findAll()` (most hits are tables
# bounded by design), everything else in the Hard Rules tables.
grep '/Custom[^/]*RepositoryImpl\.kt$' "$MAIN" > "$REPO_IMPL"
grep -E 'Service\.kt$|/service/command/' "$MAIN" > "$SVC"
grep -E '/controller/(.*/)?rest/' "$MAIN" > "$REST"
grep -E 'Repository(Impl)?\.kt$' "$MAIN" > "$REPO"
grep 'Properties\.kt$' "$MAIN" > "$PROPS"
CLASS_ANNOT='^(@[A-Za-z]+(\([^)]*\))? +)*'                 # annotations that may share the line, before the one looked for
[ -s "$MAIN" ] && tr '\n' '\0' < "$MAIN" | xargs -0 grep -lE "${CLASS_ANNOT}@Service([^A-Za-z0-9_]|\$)" > "$SVCBEAN"

g "$MAIN" '@Query\(|@Modifying'           | fmt '[PER-1] @Query/@Modifying prohibited — derived query → QueryDSL Custom*Repository'
g "$MAIN" '@ResponseStatus'               | grep -vE 'HttpStatus\.NO_CONTENT\)' | fmt '[CTL-20] @ResponseStatus only NO_CONTENT — a creating POST returns ResponseEntity.created(location), an UPSERT selects 201/204 through ResponseEntity'
g "$MAIN" "import (jakarta|javax)\.validation|@Validated$ANNOT_END" | fmt '[CTL-16] Bean Validation prohibited — Command.init{} / Service check*()'
# TX-1: per file, a class-level @Service needs a class-level @Transactional, and nothing else carries one
[ -s "$MAIN" ] && tr '\n' '\0' < "$MAIN" | xargs -0 awk -v pre="$CLASS_ANNOT" '
  function flush() {
    if (svc && !tx) print f ":" svc ": [TX-1] @Service without class-level @Transactional — annotate the class, readOnly = true on its read methods"
    if (tx && !svc) print f ":" tx ": [TX-1] class-level @Transactional on a bean that is not a @Service — a transaction is a Service method"
  }
  FNR == 1 { if (NR > 1) flush(); f = FILENAME; svc = 0; tx = 0 }
  $0 ~ pre "@Service([^A-Za-z0-9_]|$)" { svc = FNR }
  $0 ~ pre "@Transactional([^A-Za-z0-9_]|$)" { tx = FNR }
  END { if (NR > 0) flush() }
' >> "$OUT"
g "$SVCBEAN" '(^|[(,[:space:]])val [A-Za-z0-9_]+: [A-Za-z0-9_.]*Client([,)[:space:]]|$)' |
    fmt '[TX-5] outbound client injected into a @Service — call it from a Facade, a listener or the controller gate'

g "$SVC" 'throw (BusinessException|IllegalStateException|IllegalArgumentException|RuntimeException|Exception|UnsupportedOperationException)\(' |
    fmt '[SVC-17] generic/base exception thrown directly — use a named domain subclass with dedicated ErrorCode'

g "$MAIN" 'required[[:space:]]*=[[:space:]]*false' | fmt '[CTL-3] required = false forbidden — make the parameter nullable'
g "$MAIN" "@PatchMapping$ANNOT_END"       | fmt '[CTL-21] PATCH forbidden — PUT a complete body to the URI whose scope you change'
g "$MAIN" '@Operation\(|@Tag\('           | fmt '[CTL-10] @Operation/@Tag forbidden — descriptions live on properties and parameters'
g "$MAIN" 'Include\.NON_NULL'             | fmt '[CTL-14] NON_NULL forbidden — responses serialize null fields'
g "$MAIN" "@Lazy$ANNOT_END"               | fmt '[SVC-24] @Lazy forbidden — move the unnatural dependency edge'
g "$MAIN" 'Executors\.new'                | fmt '[ARC-6] Executors.new* inside a bean forbidden — use a Spring-managed executor'
g "$MAIN" 'PageImpl\('                    | fmt '[PER-13] PageImpl forbidden — PageableExecutionUtils.getPage / Page.empty'
g "$MAIN" "@SQLRestriction|@SQLDelete|@Where\(|@SoftDelete$ANNOT_END" | fmt '[PER-35] soft-delete annotation that cannot be switched off — use the shared @Filter'
g "$MAIN" '[Rr]etryable[^=]*=[[:space:]]*\{[[:space:]]*true[[:space:]]*\}' | fmt '[ARC-7] retry predicate defaults to true — the caller must state what is safe to retry'
g "$MAIN" '\.constraintName' | fmt '[SVC-28] constraint name parsed from the message — read PSQLException.serverErrorMessage.constraint'
LISTENER='@TransactionalEventListener([[:space:]]|$|\([^)]*\))'
g "$MAIN" "$LISTENER" | grep -E 'AFTER_ROLLBACK|AFTER_COMPLETION' | grep -E 'fallbackExecution[[:space:]]*=[[:space:]]*true' |
    fmt '[SVC-39] fallbackExecution on a rollback/completion listener — it would run although nothing rolled back'
g "$MAIN" "$LISTENER" | grep -vE 'AFTER_ROLLBACK|AFTER_COMPLETION|fallbackExecution' |
    fmt '[SVC-39] AFTER_COMMIT/BEFORE_COMMIT listener without fallbackExecution = true'
g "$MAIN" '@Column\([^)]*unique[[:space:]]*=[[:space:]]*true' | fmt '[PER-20] @Column(unique = true) — declare a named @Table(uniqueConstraints), none on a soft-delete column'
g "$MAIN" '@ManyToOne([[:space:]]|$|\([^)]*\))' | grep -v 'FetchType\.LAZY' | fmt '[PER-21] @ManyToOne without fetch = FetchType.LAZY — the JPA default is EAGER'
g "$REPO_IMPL" 'fun deleteAllBy'          | fmt '[PER-8] bulk delete named deleteAllBy* — name it bulkDeleteBy*'
g "$REPO" 'fun findAllBy[A-Z]'            | fmt '[PER-12] derived list query — the one listByQuery(List*Query) of the repository'
g "$REPO" '^[[:space:]]*(override[[:space:]]+)?fun get[A-Z]' | grep -v 'fun getReferenceById' | fmt '[PER-8] get* on a repository — find* for one row, list*/page* for several'
g "$MAIN" '@RequestMapping\("'           | grep -vE '@RequestMapping\("/api/v[0-9]+(/|")' | fmt '[CTL-2] endpoint outside /api/v1 — every controller is mapped under /api/v1'
g "$REST" '^import .*\.entity\.'          | fmt '[CTL-6] entity import in a Request/Response — build the Response from a Result'
g "$MAIN" "@Enumerated$ANNOT_END"         | grep -vE '\((value[[:space:]]*=[[:space:]]*)?(EnumType\.)?STRING\)' | fmt '[PER-22] @Enumerated without EnumType.STRING — the default stores the ordinal'
g "$MAIN" '(^|[[:space:]])fun validate[A-Z(]' | grep -v 'override' | fmt '[SVC-9] validate* prefix — check* throws, verify* returns a result'
g "$PROPS" '(^[[:space:]]+(@[^ ]+ +)*val [A-Za-z0-9_]+: [^=]+ = [^/]*,[[:space:]]*(//.*)?$)|(class [^(]*\(.*val [A-Za-z0-9_]+: [^,)=]+ = )' |
    fmt '[CFG-9] Kotlin default on a properties field — the default lives in the yml placeholder'
g "$MAIN" '(At|Date|Time|Timestamp)\.between\(' | fmt '[PER-17] between on a time path includes both ends — goe(from) and lt(to)'
g "$MAIN" 'Optional<|\.orElseThrow|\.orElseGet\(|findById\([^)]*\)\.(get\(\)|isPresent|isEmpty|orElse\()' | grep -v 'override fun' |
    fmt '[PER-9] Optional in Kotlin code — findByIdOrNull(id) ?: throw'

LC_ALL=C g "$MAIN" "\"[^\"]*$HANGUL" | LC_ALL=C sed -E 's#[[:space:]]//[[:space:]].*$##' |
    LC_ALL=C grep -E ":[0-9]+:.*(throw [A-Z][A-Za-z]*\\(|[^.A-Za-z_](requireValid|require|check|requireNotNull|checkNotNull|error)\\().*\"[^\"]*$HANGUL" |
    fmt '[SVC-15] thrown message must be English — Korean belongs in the line comment'

g "$REPO_IMPL" "@(Repository|Component)$ANNOT_END" | fmt '[PER-2] stereotype on Custom*RepositoryImpl forbidden — *Impl suffix auto-registers'
g "$REPO_IMPL" "@Transactional$ANNOT_END"          | fmt '[PER-3] @Transactional on Custom*RepositoryImpl forbidden — transaction boundary belongs to the calling Service'

g "$TEST" 'restoreSharedDoubles'          | fmt '[TST-24] restoreSharedDoubles restores nothing — springmockk clears shared mocks after each test'
g "$TEST" "@(DirtiesContext|TestPropertySource|ActiveProfiles|WebMvcTest|DataJpaTest)$ANNOT_END" | grep -v 'TestSupport\.kt:' |
    fmt '[TST-3] forks the shared Spring context — configure it once in the test support'

ANN_TOP='  /^@(Service|Component|RestController|Controller|Repository|Configuration)([^A-Za-z0-9_]|$)/ { bean = 1 }
'
ANN_MAIN='      if (t ~ /(^|[[:space:]])private[[:space:]]+((suspend|inline|tailrec)[[:space:]]+)*fun[[:space:]]/ &&
          full ~ /@(Transactional|Async|Retryable|Cacheable|CacheEvict|CachePut)([^A-Za-z0-9_]|$)/)
        hit("TX-4", "proxy annotation on a private method does nothing — a public method another bean calls")
      if (t ~ /(^|[[:space:]])data[[:space:]]+class[[:space:]]/ && full ~ /@(Entity|Embeddable|MappedSuperclass)([^A-Za-z0-9_]|$)/)
        hit("PER-29", "JPA type declared as a data class — a plain class without equals/hashCode")
      if (bean && full !~ /@(Volatile|Autowired|Value)([^A-Za-z0-9_]|$)/ &&
          (t ~ /^    ((private|protected|internal)[[:space:]]+)+var[[:space:]]/ ||
           t ~ /^    ((private|protected|internal)[[:space:]]+)+val[[:space:]]+[A-Za-z0-9_]+[^=]*=[[:space:]]*(mutable(List|Map|Set)Of|HashMap|ArrayList|HashSet|LinkedHashMap|ArrayDeque)[[:space:]]*[<(]/))
        hit("ARC-9", "mutable field on a singleton bean — a thread-safe type (Atomic*, ConcurrentHashMap, @Volatile)")
'
ann "$MAIN" main
