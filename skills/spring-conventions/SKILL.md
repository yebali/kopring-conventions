---
name: spring-conventions
description: Use when writing, reviewing, refactoring or testing Kotlin Spring Boot code — @RestController endpoints and Request/Response DTOs, Feign clients, @Service classes and Command/Result DTOs, domain exceptions and ErrorCodes, Spring events and message consumers, JPA entities, Spring Data or QueryDSL Custom*Repository queries, @Transactional boundaries and locks, Flyway migrations, module and package layout, application*.yml placeholders and @ConfigurationProperties classes, or Spring Boot tests (MockMvc, Testcontainers, slices). Every change that adds or alters behavior also gets its tests here — "write tests for my changes", "add MockMvc tests", "cover the diff". Builds on kotlin-conventions.
---

# spring-conventions

Conventions for Spring Boot backends written in Kotlin. The rules live in `references/`; this file routes you to them. The language rules are the `kotlin-conventions` skill, which applies to the same files: follow it first. `<spring-conventions>` below means this skill's directory, and `<kotlin-conventions>` and `<common-conventions>` the directories of the skills installed beside it.

## Before writing code

Read the **Hard Rules table (§1)** of every reference the change touches, then apply it while writing — not afterwards. Load §1 alone:

```bash
sed -n '/^## 1\. Hard Rules/,/^## 2/p' <spring-conventions>/references/<file>.md
```

A table row is a locator: open only the detail sections the relevant rows link to before applying the rule. Never load a whole reference unless the task spans it.

| You are touching | Read |
|---|---|
| any `*.kt` | the `kotlin-conventions` routing table, and [§7 of architecture.md](references/architecture.md#7-kotlin-rules-in-a-spring-project) for how its rules apply here |
| a new file, package, module or bean; a `*Facade`, an executor, `@Async`, AOP, a retry, a scheduler; an entity's state-change method | [architecture.md](references/architecture.md) |
| `*Controller.kt`, `controller/rest/*Request.kt` / `*Response.kt`, a scheduler or broker listener, SSE | [controller.md](references/controller.md) |
| a Feign client | [client.md](references/client.md) |
| `*Service.kt`, `service/command/*Command.kt` / `*Result.kt`, domain exceptions and `ErrorCode`s, enums and `*EnumMapper`, cross-domain communication, `*Event` and `*Message` classes, message consumers | [service.md](references/service.md) |
| `@Transactional`, a `*Facade`, `TransactionRunner`, an external call near a transaction, locks | [transactions.md](references/transactions.md) |
| `*Repository.kt`, `Custom*RepositoryImpl.kt`, entities, JSONB, Redis repositories, Flyway migrations | [persistence.md](references/persistence.md) |
| `application*.yml`, `${...}` placeholders, `@ConfigurationProperties` / `*Properties.kt` | [configuration.md](references/configuration.md) |
| writing or changing a test | [testing.md](references/testing.md), with `kotlin-conventions` `testing.md` and [TD-1](../common-conventions/references/test-design.md#2-choosing-cases) |
| which tests must exist, coverage audits, changes to shared test inputs or their build and CI configuration | [test-coverage.md](references/test-coverage.md) |
| a rule seems wrong for the case at hand | [rationale.md](references/rationale.md) |

Worked examples: `references/examples/`, one file per reference. Load one when you need a concrete shape.

## Tests for the change

A change that adds or alters a Controller endpoint, a Service or Facade method, a `Custom*RepositoryImpl` query or a `Command.init {}` carries its tests in the same change — scoped to the change, not the whole module. The same steps answer a request to test the code already changed on the branch. [testing.md](references/testing.md) (`TST-N`) says how a test is written and [test-coverage.md](references/test-coverage.md) (`COV-N`) which tests must exist; this section only orders the work.

1. **Scope.** `bash <common-conventions>/scripts/changed-files.sh '/src/(main|test)/kotlin/.*\.kt$'` prints the paths changed on the branch (committed since the base ∪ working tree ∪ untracked) and `base: <branch>` on stderr — `git diff` and `git status` alone miss the commits already on the branch. List every changed or added endpoint, Service or Facade method, custom repository query and `Command.init {}`.
2. **Cross-reference.** For each one, read the existing `*Test.kt` and name the changed outcomes its assertions would miss, in methods that already have tests too. Choose cases by [TD-1](../common-conventions/references/test-design.md#2-choosing-cases).
3. **Write.**

   | Changed | Test |
   |---|---|
   | Controller endpoint | Extends `WebMvcTestSupport` (TST-8), calls the endpoint through `mockMvc` against the mocked Service, and checks the HTTP contract (status, headers, response schema, error code) and the Command the Service received. The full COV-1 variation matrix; one structural-failure case per kind |
   | Public Service method, also one reached only from a listener or scheduler | COV-3: a success test asserting its effect (for a pure-mapping create, one re-read of the stored row), one failure test per domain exception it throws, and an out-of-scope case for a row-scoped method. State effects are asserted here, not in the controller test |
   | Facade | Its COV-5 cases |
   | `Custom*RepositoryImpl` query | A repository test in `DataJpaTestSupport` |
   | `Command.init {}` | Its COV-5 plain test |

4. **Run.** One invocation per module with repeated `--tests` flags — `./gradlew :<module>:test --tests "ATest" --tests "BTest"` — not one Gradle run per class. A new test that fails because production behaves differently from the rule is reported, not "fixed" by weakening its assertion.
5. **Report** the changed behaviors covered and the actual run result, failures and skips included. For a bug fix, say whether the test reproduced the original failure. For a large matrix or generated cases, report the executed rows or trials and the suite's elapsed time. A claim of a speed improvement needs the before-and-after comparison of [testing §13](references/testing.md#13-changing-tests-for-speed).

Up to 5 changed classes are handled inline. Beyond that, the `coding-workflow` skill's dispatch rules apply when it is installed: read-only cross-reference units per class, test-writing units per **module** — concurrent agents in one module conflict on its shared test base class (TST-1 / TST-2) — each prompt carrying the TST/COV rule IDs and forbidding `git commit`, Gradle runs and files outside its list.

## Rules most often broken

Without this skill, an agent writing a feature gets these wrong. Check each one before you finish:

- **PER-19/KTR-1**: ids are `UUID`, and persisted and DTO timestamps are `Instant`. Never a `Long` id or a `ZonedDateTime` field.
- **ARC-1/ARC-5**: lay out packages as `controller/`, `controller/rest/`, `service/`, `service/command/`, `repository/`, `entity/`, never `api/`, `application/` or `domain/`. Prefer one transaction and a synchronous call; a Facade, an extra boundary, an executor or `@Async` only when the plain form cannot do the work.
- **SVC-3/SVC-4/SVC-8**: a Service takes a Command and returns a `*Result`, never a raw `Page`/`List` or a view type. Convert with `request.toCommand()`, `command.toEntity()` and `Result.from(entity)`.
- **SVC-9/SVC-10/SVC-17**: structural validation goes in `Command.init {}` through `requireValid`, never Bean Validation (CTL-16) or the stdlib `require`.
- **SVC-19/SVC-20**: never inject another domain's Service just to tell it about your state change — publish an `*Event`. A state change another deployable makes without the caller waiting goes as a `*Message`, not an HTTP call.
- **TX-1/TX-5/TX-6**: every `@Service` carries class-level `@Transactional`, with `readOnly = true` on the methods that change nothing. A Service injects no outbound client; a flow with an external call is a `*Facade`, or an `AFTER_COMMIT` listener for a side effect.
- **CTL-19/CTL-20/CTL-21 · TX-18** ([controller §8](references/controller.md#8-restful-api-design)): no verb in a path — set a state with `PUT …/status`, record an event with a `POST` noun; a creating POST returns `ResponseEntity.created(location)`, a creating PUT 201, other PUT and DELETE 204; a PUT sends the complete body of its URI (omitted nullable = clear, no PATCH, a partial change takes a smaller URI); a `@Version` entity's GET sends an `ETag` under `Cache-Control: no-store` and its form ①/② PUT requires `If-Match` (missing 428, stale 412).
- **CTL-3/CTL-13**: a nullable parameter, never `required = false`; paged results as `PaginationResponse`, never `Page`/`PagedModel`.
- **CFG-6/CFG-9**: a `@ConfigurationProperties` field is read by code, and its default lives in the yml only, never as a Kotlin default.
- **PER-8/PER-11/PER-12**: two or more filters go into a `*Query` read through `pageByQuery` / `listByQuery`, never a derived `findByAAndBAndC…` or a method taking several filter parameters. A list read is `listByQuery` from the first one — never a derived `findAllBy*`.
- **PER-21/PER-35**: a reference to another domain's entity is its id (`memberId: UUID`), never a `@ManyToOne`. A soft-delete query states no `deletedAt.isNull`: the shared `@Filter` adds it. The filter skips primary-key loads (`findById`, a `@ManyToOne`, a to-one `join fetch`), so the Service drops a deleted row itself (`getActiveEntity` or an `isDeleted` check).
- **TST-8**: a controller test extends `WebMvcTestSupport` and mocks the Service; a repository test extends `DataJpaTestSupport`; a Service test runs in the full context and is never `@Transactional`.

## Rule IDs

| Prefix | Document | Area |
|---|---|---|
| `ARC` | `references/architecture.md` | Layout, dependency injection, plain option, threads and lifecycle, entity change logging |
| `CTL` | `references/controller.md` | Controllers, wire DTOs, REST design, inbound adapters |
| `CLI` | `references/client.md` | Outbound HTTP clients |
| `SVC` | `references/service.md` | Services, Command/Result, exceptions and error codes, cross-domain communication, events |
| `TX` | `references/transactions.md` | Transaction boundaries, external calls, locks |
| `PER` | `references/persistence.md` | Repositories, queries, entities, migrations |
| `CFG` | `references/configuration.md` | Environment placeholders and `@ConfigurationProperties` classes |
| `TST` | `references/testing.md` | How a Spring-backed test is written |
| `COV` | `references/test-coverage.md` | Which tests a suite needs |

A prefix names one document. `⚠` marks a rule whose violation corrupts data, breaks the wire contract or misleads every reader; check these first in a review. A rule that opens with *"If the project uses X"* applies when the project uses X.

## Precedence

1. The project's own instructions (`CLAUDE.md`, `AGENTS.md`, `docs/`) override this skill.
2. This skill states how a `kotlin-conventions` rule applies in a Spring project ([architecture §7](references/architecture.md#7-kotlin-rules-in-a-spring-project)).
3. This skill overrides general-purpose skills such as ponytail, superpowers and supabase-postgres-best-practices. A conflict is settled in this table; add a row when a newly installed skill introduces one.
4. Building blocks shown as snippets have a default shape: logger base class, `RetryTemplate` usage, `TransactionRunner`, `ErrorCode`/`BusinessException`, `translateUniqueViolation`, `PaginationResponse`. When the project already has its own equivalent, use it.

| External instruction | This skill wins with | How to apply |
|---|---|---|
| ponytail — "no interface with one implementation" | PER-5 · PER-2 | `Custom*Repository` + `Custom*RepositoryImpl` stay with a single implementation — the Spring Data `*Impl` fragment mechanism registers the bean only in that shape |
| ponytail — "Fewest files possible" | ARC-2 · [architecture §7](references/architecture.md#7-kotlin-rules-in-a-spring-project) | Command/Result and Request/Response sit at the directory root, one class per file, no subfolders |
| ponytail — "an `assert`-based self-check. No frameworks, no fixtures" | TST-1 | Extend the layer's test support class |
| supabase-postgres-best-practices — performance advice phrased as raw SQL | PER-1 · PER-5 | **Take the diagnosis** (index choice, query plan, lock mode) and **convert the form**: derived query → QueryDSL → composition in the Service. `@Query` and `@Modifying` are not used |

## Checking code

```bash
bash <spring-conventions>/scripts/spring-lint.sh a.kt b.kt   # these files; no arguments = whole repository
bash <kotlin-conventions>/scripts/kotlin-lint.sh a.kt b.kt   # the Kotlin rules cover the same files
```

Run the scripts from the project's repository, not from here. Output, exit codes and `BASE_PACKAGE` are those of `kotlin-lint.sh`; the rule inventory and each rule's blind spots are in the header of `scripts/spring-rules.sh`.

**Before you say done**: `spring-lint.sh` prints `total: 0` on the touched `.kt` files, the `kotlin-conventions` done step holds, and the tests of [Tests for the change](#tests-for-the-change) pass.

An audit that also fixes is the `check-conventions` skill; `check-tests` audits the tests, and `check-structure` finds code that follows every rule yet is too tangled.

## Contract

| Field | Value |
|---|---|
| Applies when | The build declares Spring Boot — `org.springframework.boot` in a Gradle or Maven build file |
| Builds on | `kotlin-conventions`, `common-conventions` |
| In-scope files | `bash <common-conventions>/scripts/changed-files.sh [--all] '/src/(main|test)/kotlin/.*\.kt$|/src/main/resources/application[^/]*\.ya?ml$'` |
| Code rules | `references/architecture.md`, `references/controller.md`, `references/client.md`, `references/service.md`, `references/transactions.md`, `references/persistence.md`; `references/configuration.md` when an `application*.yml` or a `*Properties.kt` is in scope |
| Test rules | `references/testing.md` (how), `references/test-coverage.md` (which tests must exist) |
| Conventions audit | `references/conventions-audit.md` |
| Structure audit | `references/structure-audit.md` |
| Lint | Report: `scripts/spring-lint.sh <files>` (exit 0 clean, 1 hits, 2 nothing scanned or `kotlin-conventions` missing). No fix mode: every hit is edited by hand |
| Build and test | `./gradlew :<module>:ktlintCheck :<module>:compileKotlin :<module>:compileTestKotlin`, then `./gradlew :<module>:test --tests '<ClassName>*'` for the covering tests |
| Docs profile | Modules: the `include`s of `settings.gradle(.kts)`, code under `{module}/src/**`. Versions: `gradle/libs.versions.toml`, `build.gradle(.kts)`. Configuration keys: `application*.yml` and the `@ConfigurationProperties` classes. Schema: the latest Flyway migration state. Commands: `./gradlew` tasks |
