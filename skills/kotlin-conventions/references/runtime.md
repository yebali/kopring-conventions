# Kotlin Runtime

**Owns:** How code behaves when it runs: time and durations, logging, failure handling, coroutines, files and streams. **Read when:** Code reads the clock, logs, catches an exception, bridges a coroutine or touches a file.

## 1. Hard Rules

| ID | ⚠ | Rule | Detail |
|---|---|---|---|
| KTR-1 |  | Persisted and DTO timestamps are `Instant`, a calendar date is `LocalDate`; `ZonedDateTime` only for arithmetic in the application time zone | [§2](#2-time-and-durations) |
| KTR-2 |  | Date boundaries (today, year, month) use the application time zone; never `ZoneId.systemDefault()` | [§2](#2-time-and-durations) |
| KTR-3 |  | Where a `ZonedDateTime` still appears, compare and order it through `isBefore`/`isAfter`/`isEqual` or `toInstant()`, never `equals`/`<`/`compareTo` | [§2](#2-time-and-durations) |
| KTR-4 |  | Durations in code are `java.time.Duration`, never a number with a unit suffix | [§2](#2-time-and-durations) |
| KTR-5 |  | Production code reads the current time from an injected `Clock` (`Instant.now(clock)`), never the no-argument `now()` | [§2](#2-time-and-durations) |
| KTR-6 | ⚠ | Log through the project's single logger idiom (default: the inherited `logger` of a `Logger` base class); never call `LoggerFactory` / `KotlinLogging.logger` per class | [§3](#3-logging) |
| KTR-7 |  | Application logs read `{Subject} {action}: key=value, …` at the level §3 assigns; every operation leaves an INFO line with its result, and a line repeated inside one operation is DEBUG | [§3](#3-logging) |
| KTR-8 |  | Never log a password, token or secret, or interpolate a whole command or properties object | [§3](#3-logging) |
| KTR-9 |  | A data class holding a secret overrides `toString` to mask it | [§3](#3-logging) |
| KTR-10 |  | Absorb a failure only for a best-effort side effect, and log it at WARN with the exception | [§4](#4-failure-handling) |
| KTR-11 |  | Catch the narrowest type; catch `Throwable` only to clean up and rethrow; `runCatching` only where a failure is absorbed | [§4](#4-failure-handling) |
| KTR-12 |  | No `runCatching` inside a `suspend` function; a catch there rethrows `CancellationException` | [§4](#4-failure-handling) |
| KTR-13 |  | A failed remote lookup degrades to empty only for display enrichment, and its KDoc says so | [§4](#4-failure-handling) |
| KTR-14 |  | `runBlocking` only at the boundary to a blocking API | [§5](#5-coroutines) |
| KTR-15 |  | File system code uses `java.nio.file.Path`/`Files` and `Path.of`; `java.io.File` only where an API requires it | [§6](#6-files-and-streams) |
| KTR-16 |  | Whoever opens a stream closes it; no open stream inside a DTO | [§6](#6-files-and-streams) |

## 2. Time and durations

**KTR-1** — Persisted and DTO timestamps are `Instant`, stored in a `timestamptz` column: a point in time has no zone, so equality and ordering need no care and the value is the same on every host. On the wire it is ISO-8601 in UTC (`2026-11-13T05:00:00Z`), and the client shows it in the user's zone; a request value may carry any offset (`2026-11-13T14:00:00+09:00`) and is read as the same instant. `ZonedDateTime` and `LocalDateTime` appear only in in-memory arithmetic that needs the application time zone — a date boundary (KTR-2) — and never in a stored type, a DTO or a signature between components. A calendar date with no time of day — a birthday, a due date, a business day — is a `LocalDate` in a `date` column, never a midnight timestamp, whose date shifts with the zone it is read in.

**KTR-2** — A date boundary — today, the current year or month, a code number's date part — uses the application time zone (e.g. `appProperties.timeZone`, bound from `app.time-zone`): `LocalDate.now(appProperties.timeZone)`, `Year.now(appProperties.timeZone)`. Never `ZoneId.systemDefault()`: containers run in UTC and local machines in the developer's zone (e.g. Asia/Seoul), so the same instant falls on different dates.

**KTR-3** — Where a `ZonedDateTime` still appears (KTR-1), compare and order it through `isBefore`/`isAfter`/`isEqual` or `toInstant()`, never `equals`/`==` or the comparison operators and ordering functions on the raw value (`<`, `<=`, `compareTo`, `maxOf`, `sortedBy`): `equals` also compares the zone, and `compareTo` breaks a tie between equal instants by local date-time and zone, so one instant in two zones is unequal (`09:00+09:00` vs `00:00Z`: `isEqual` is true, `a <= b` is false). An `Instant` has none of this; compare it with the plain operators.

**KTR-4** — A duration in code is a `java.time.Duration`: `Duration.ofSeconds(30)`, not `const val X_SECONDS = 30L` multiplied by `1000L` at the use site.

---

**KTR-5** — Production code reads the current time from an injected `java.time.Clock` (`Instant.now(clock)`, `LocalDate.now(clock)`), never the no-argument `now()`. The clock is `Clock.system(<application zone>)`. A date boundary in the application time zone (KTR-2) — "today", a numbering year, an expiry — is then testable at any instant: a test passes a clock it controls. A type that holds state takes the time as a parameter (`delete(now)`, `isExpiredAt(now)`) instead of holding a clock. Test code may call `now()` to build fixtures.

## 3. Logging

**KTR-6** — Log through the project's single logger idiom; never `LoggerFactory.getLogger(…)` or a per-class `KotlinLogging.logger`. The default idiom is the `Logger` base class below — a project may already have its own equivalent; use that. A class whose supertype already declares a `logger` member (a framework base class that logs through commons-logging) uses a file-level `private val log = KotlinLogging.logger {}`. An inherited member wins over a companion-object member, so in such a class `companion object : Logger()` is shadowed and `logger.info { … }` compiles as commons-logging `Log.info(Object)`, logging the lambda object; a file-level `logger` is shadowed the same way, hence `log`. [Example](examples/runtime.md#ktr-6--logger-base-class)

The default logger base class (kotlin-logging):

```kotlin
abstract class Logger {
    val logger by lazy { KotlinLogging.logger(this::class.java.name.removeSuffix("\$Companion")) }
}
// class OrderService(...) : Logger()      — a class with no other supertype
// companion object : Logger()             — a class that already extends something else (no inherited `logger`)
```

**KTR-7** — An application log reads `{Subject} {action}: key=value, key=value`; never `key: value`. Ids, email and client IP may be logged. The level follows the tables below.

✅ `logger.info { "Order shipped: id=$id, shippedBy=$memberId" }` — ❌ `logger.info { "order shipped - id: $id" }`

Prod keeps only INFO and above, so it must still show what ran and how it ended. Volume is cut by removing repetition, not by removing operations.

| Level | When | Content | Example | Not this level |
|---|---|---|---|---|
| ERROR | A failure that needs action: risk of data loss or inconsistency, a dead-letter quarantine, a failed rollback, exhausted retries, a 5xx | Pass the exception object (`logger.error(e) { … }`) | `Ship order message quarantined to dead letter`, `Refund rollback failed` | A transient failure that recovers on its own, or a client disconnect → WARN or DEBUG |
| WARN | An anomaly that was recovered or skipped: dropped or skipped input, one retry attempt, a best-effort failure (KTR-10), a rejected request (a 4xx), a security-relevant failure (sign-in failure, two-factor mismatch, permission denial) | Pass the exception object for a failure. A 4xx is one line without a stack trace | `Sign in failed - wrong password`, `Ship order failed, redelivering` | A normal branch of the flow → INFO or DEBUG |
| INFO | Every operation logs at least one INFO line with its result. An operation is a user action, an event or message received across an async boundary (an after-commit listener, a broker message), a job run, a single-entity state change, a startup or shutdown fact, or the recovery from a failure | Name the target (id or path) and log the result: what was created, changed, deleted or skipped (ids, counts). An async receipt is logged on receipt, and its handler logs the result. A collection is listed only when its size is bounded, otherwise counted. The actor is not written into the message on a request thread, because the MDC adds it (below). A line on another thread (message listener, executor) names the actor itself (`actorId=`) when the message carries one | `Order canceled: id=…, memberId=…`, `Expired carts removed: count=…`, `Stock sync: productCount=…, updated=…` | A line repeated inside one operation → DEBUG |
| DEBUG | ① A line repeated inside one operation: per chunk, progress tick, loop item or scheduler tick — never the line of a single state change, which stays INFO. ② An intermediate step or a timing. ③ A synchronous "requested" line, but only when the same thread always ends in a result INFO line or an error line of the central exception handler naming the same target. ④ The repeats of a failure that was already reported | Same shape as INFO | `Chunk received`, `Export progress`, `File copy requested` | The only record of an operation or of its result → INFO |
| TRACE | Not used | | | |

DEBUG is enabled only in non-prod profiles (e.g. `local`, `dev`, `release`). Choose the level in this order, and stop at the first match:

| Order | Question | Level |
|---|---|---|
| 1 | Does the failure need someone to act? | ERROR |
| 2 | Is it an anomaly that was recovered or skipped, a 4xx, or a security-relevant failure? | WARN |
| 3 | Is it repeated inside one operation, or does an INFO line in the same thread already record the same fact and result? | DEBUG |
| 4 | Anything else that ran, was received or changed state | INFO |

Repetition:

| Situation | Rule |
|---|---|
| A timer or an unbounded loop repeats the same failure | Log WARN or ERROR when the failure starts, DEBUG while it persists, and INFO when it recovers. Use one thread-safe field in the same class, not a helper class (KTD-9) |
| The same input keeps arriving (an unknown code, an address collision) | Log WARN once per key and DEBUG afterwards. The key identifies the same fact, for example source id plus address |
| A bounded retry (`withRetry`, a redelivery limit) | Log WARN per attempt and ERROR when the retries run out |
| Read-only access that exposes file contents: download, preview, stream, static file access | INFO once per user action. Thumbnails, later byte ranges of the same content and cache hits are DEBUG. Plain list, detail and search queries log nothing |
| *If the project records an audit trail:* the code that writes audit rows | Failure lines only, because the audit row records the fact |

**Actor and request id.** A logging filter puts the authenticated principal's user id and the incoming `X-Request-Id` into the MDC for the request thread, and the log pattern prints them after the level as `[u=… r=…]`. Every line of a request carries its actor. The request id joins the lines of one request across services.

Profiles: the base logging config sets `root: WARN` and the application's base package to `INFO`. `local`, `dev` and `release` raise the base package to DEBUG, and `prod` keeps the base.

**KTR-8** — Never log a password, token, secret or key — log the fact only. Never interpolate a whole command, request or properties object (`command=$command`); list the fields the message needs.

**KTR-9** — A data class that holds a secret (password, token, private key, client secret) overrides `toString` and masks or omits it (`accessToken=***`).

## 4. Failure handling

**KTR-10** — Absorb a failure only for a best-effort side effect whose failure must not fail the caller: cleanup, notification enrichment, metrics. Log it at WARN with the exception object (`logger.warn(e) { … }`). Never a silent `runCatching {}` or an empty `catch`.

**KTR-11** — Catch the narrowest exception type. Catch `Throwable` only to clean up and rethrow. `runCatching` catches `Throwable`, so it appears only where a failure is absorbed on purpose: a best-effort side effect (KTR-10) and a compensating call. Code that rethrows the failure or converts it into another exception uses `try`/`catch` on the specific type — never `runCatching { … }.getOrElse { throw … }`.

**KTR-12** — No `runCatching` inside a `suspend` function: it also catches `CancellationException` and swallows the coroutine's cancellation. Catch the specific type with `try`/`catch`. `CancellationException` extends `IllegalStateException`, so a catch whose type covers it (`IllegalStateException`, `RuntimeException`, `Exception`) is preceded by `catch (e: CancellationException) { throw e }`.

**KTR-13** — A remote lookup may degrade to an empty result only when it enriches a display (names, avatars). Its KDoc states the absorbed failure — the "absorbs a failure" trigger of KTS-11.

## 5. Coroutines

**KTR-14** — `runBlocking` appears only at the bridge between blocking code and a coroutine API (e.g. gRPC stub calls).

## 6. Files and streams

**KTR-15** — File system code uses `java.nio.file.Path`, `Files` and `Path.of`. `java.io.File` appears only where an API takes one and offers no `Path` form (`ProcessBuilder.directory(File)`); `MultipartFile` uses `transferTo(path)`.

**KTR-16** — Whoever opens a stream closes it (`use {}`). A DTO never carries an open stream; return a `Path`, or a writer the caller drives.
