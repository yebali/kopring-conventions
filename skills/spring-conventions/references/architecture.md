# Spring Architecture

**Owns:** Module and package layout, dependency injection, the choice between the plain form and an advanced framework feature, threads, retries and bean lifecycle, and entity change logging. **Read when:** Adding a file, package, module or bean, or reaching for a Facade, an executor, `@Async` or AOP.

## 1. Hard Rules

| ID | ⚠ | Rule | Detail |
|---|---|---|---|
| ARC-1 |  | A new file, package or module follows the module and package layout table | [§2](#2-module-and-package-layout) |
| ARC-2 |  | No sub-domain inside a domain that replicates the layer tree | [§2](#2-module-and-package-layout) |
| ARC-3 |  | Search the shared util locations before writing a util; place it by scope of use | [§2](#2-module-and-package-layout) |
| ARC-4 |  | Constructor injection only | [§3](#3-dependency-injection) |
| ARC-5 |  | Plain control flow first: one Service transaction, a synchronous call, assembly in the controller — a Facade, extra boundaries, executors, `@Async` and AOP only when the plain form cannot work | [§4](#4-prefer-the-plain-option) |
| ARC-6 |  | No `Executors.new*` or unbounded thread-per-task inside a bean; run background work on a Spring-managed executor | [§5](#5-threads-retries-and-lifecycle) |
| ARC-7 |  | Retry only transient, repeat-safe failures, through one shared mechanism (`RetryTemplate` or the project's helper); never a hand-written loop | [§5](#5-threads-retries-and-lifecycle) |
| ARC-8 |  | Long-running work starts on `ApplicationReadyEvent` and stops in `@PreDestroy` | [§5](#5-threads-retries-and-lifecycle) |
| ARC-9 | ⚠ | A singleton bean's mutable field is a thread-safe type; request data never lives in a bean field | [§5](#5-threads-retries-and-lifecycle) |
| ARC-10 |  | A time-of-day `@Scheduled(cron)` declares `zone` as the application time zone | [§5](#5-threads-retries-and-lifecycle) |
| ARC-11 |  | An entity state-change method logs the fields it assigns at INFO, `id` first; an unbounded bulk change uses bulk DML and one INFO summary instead | [§6](#6-entity-change-logging) |
| ARC-12 |  | A service does not repeat a change its entity already logged | [§6](#6-entity-change-logging) |

## 2. Module and package layout

**ARC-1** — A new file, package or module goes where the tables below place it. Layer packages take the names in the tables; `api`, `application` and `domain` are never used, neither as a layer inside a domain nor as a package wrapping the domains.

**Modules**

| Module kind | Package | Role |
|---|---|---|
| a deployable service | `<root>.<service>.*` | its domains plus the module-level infrastructure packages below |
| a shared pure-Kotlin module | `<root>.<shared>.*` | domain models · message definitions · constants · the `ErrorCode` interface and `CommonErrorCode` (no Spring) |
| a shared Spring module | `<root>.<shared-spring>.*` | shared Spring configuration and web components · `GlobalExceptionHandler` · pagination · broker transport |

**Inside a service module** (`<root>.<service>`)

| Package | Holds |
|---|---|
| `<domain>.controller` | `@RestController` classes |
| `<domain>.controller.rest` | `*Request` / `*Response` ([CTL-5](controller.md#4-request-and-response-dtos)) |
| `<domain>.<broker>` (e.g. `order.kafka`) | inbound message handlers (`*Listener`) of that broker, never in a Service package ([CTL-28](controller.md#10-non-http-inbound-adapters)) |
| `<domain>.service` | `@Service` use cases, `*Facade` flows ([TX-6](transactions.md#3-external-calls-and-compensation)) and role-suffixed `@Component` beans ([SVC-34](service.md#10-service-vs-component)) |
| `<domain>.service.command` | `*Command` / `*Result` ([service §3](service.md#3-command-and-result)) |
| `<domain>.repository` | repositories, `Custom*Repository` / `Custom*RepositoryImpl` |
| `<domain>.repository.query` | `*Query` |
| `<domain>.entity` | JPA entities |
| `<domain>.enumerate` | service-layer enums |
| `<domain>.event` | the in-process `*Event` classes this domain publishes, and the listeners for events from other domains that it reacts to ([SVC-37](service.md#11-spring-events)) |
| `<domain>.exception` | the domain's named exceptions |
| `<domain>.client` | a Feign client used by that domain only ([CLI-1](client.md#2-feign-clients)) |
| `<domain>.util` · `<domain>.config` | domain-internal utils (ARC-3) and configuration |
| `client` | a Feign client used by two or more domains |
| `config` | module-wide configuration |
| `util` | utils shared by several domains; `util/exception/ErrorCode.kt` ([§14](service.md#14-errorcode-numbering)) |

The structure inside a domain follows [ARC-2](#2-module-and-package-layout): the direct children are layer directories, and no sub-domain replicates the layer tree. Util placement follows [ARC-3](#2-module-and-package-layout).

**ARC-2** — No sub-domain inside a domain that replicates the layer tree. A domain's typical direct children are the layer directories (`controller` with `rest`, `entity`, `enumerate`, `event`, `exception`, `repository` with `query`, `service` with `command`, `client`, `util`, `config`). The test is only "does that child replicate the layer tree", not "is its name a layer name": a group inside one layer (`order/{controller,entity,repository,service}/archive/`), an absorbed external tool tree (`order/importer/{connection,extract,sink,…}/`) and single-purpose directories (`order/lock/`) are all legitimate. A domain is top-level rather than parent-owned unless both hold: ① its table hangs off another domain's aggregate root through a foreign key with `ON DELETE CASCADE`, and ② that domain is its only external consumer. ① alone misjudges: when domain A's table cascades from domain B's root but B also consumes A back, ② fails and A stays top-level. A parent-owned type sits inside the parent's domain, so its reference to the root is a same-domain `@ManyToOne` ([PER-21](persistence.md#6-entity-mapping)).

✅ `order/{controller,entity,service,…}/OrderAttachment*.kt` — ❌ `order/attachment/{controller,entity,service,…}/`.

**ARC-3** — Before writing a util, search the locations below and reuse what exists. Logic shared by 2+ modules is promoted to a shared module, never re-implemented inside a domain.

| Scope of use | Location |
|---|---|
| Shared by 2+ modules, pure Kotlin (no Spring) | the shared pure-Kotlin module's `util` package |
| Shared by 2+ modules, Spring-dependent | the shared Spring module |
| Shared across several domains within one module | `{module}/.../util/` |
| Internal to a single domain | `{module}/.../{domain}/util/` |

## 3. Dependency injection

**ARC-4** — Constructor injection only in production code; a test class takes `@Autowired lateinit var` fields ([TST-2](testing.md#2-test-infrastructure))

## 4. Prefer the plain option

**ARC-5** — An advanced framework feature is introduced only when the plain form cannot express the work. The plain form is one Service method — one transaction ([TX-1](transactions.md#2-transaction-boundaries)) — a synchronous call, and assembly at the call site (the inbound adapter). The advanced forms are a `*Facade` ([TX-6](transactions.md#3-external-calls-and-compensation)), extra transaction boundaries (`inTx`, `REQUIRES_NEW`), a dedicated `ThreadPoolTaskExecutor` `@Configuration`, AOP, `@Async` and custom propagation.

Before writing a Facade, pass the **upper gate**:

> **If the controller makes the external call and passes its answer in the Command, does the Service method stay one plain transaction?** If yes, do that and write no Facade.

- **Passes** when the call's arguments come from the Command or a constant: the controller calls one remote reader before its Service and passes the answer in the Command; the reader call carries no decision of its own, and the Service still validates against it. In this case [CTL-30](controller.md#12-thin-controller) lets the controller make the call.
- **Does not pass** when the call is sandwiched — its input read from a row and its output written back to it — or when the flow must compensate. Then it is a Facade ([TX-6](transactions.md#3-external-calls-and-compensation)); loading the row in two transactions is the structural price of [TX-5](transactions.md#3-external-calls-and-compensation), not a ARC-5 violation.
- **Never move DB work out of its Service method** to satisfy the gate — that splits a unit that must commit together. What moves is the external call's location.
- **Executors follow the same rule**: before adding a per-domain `ThreadPoolTaskExecutor` `@Configuration`, check whether an existing executor or a synchronous call does the work (ARC-6).

**Hoisted call sites.** Keep them in one canonical list of this shape; [TX-6](transactions.md#3-external-calls-and-compensation) and [CTL-30](controller.md#12-thin-controller) point here.

| Controller method | Remote reader call | Command field | Service method |
|---|---|---|---|
| `OrderController.createOrder` *(illustrative)* | `PaymentClient.listAvailableMethods` (payment methods the member may use) | `availablePaymentMethods` | `OrderService.createOrder` |

## 5. Threads, retries and lifecycle

**ARC-6** — No `Executors.new*` and no thread per task inside a bean. Background work runs on a Spring-managed executor, and ARC-5 limits adding new executors.

**ARC-7** — A retry goes through one shared mechanism — Spring's `RetryTemplate` (`org.springframework.core.retry`) or `@Retryable` by default, or the project's existing helper such as `withRetry` — never a hand-written retry loop. The retry predicate is required: retry only failures that are transient and safe to repeat — never a 4xx, a validation failure, or a non-idempotent call without an idempotency key. A `RetryPolicy` or `@Retryable` without `includes`/`predicate` retries every exception, and a helper takes the predicate without a default (never `isRetryable = { true }`).

```kotlin
private val retryTemplate = RetryTemplate(
    RetryPolicy.builder()
        .maxRetries(3)
        .delay(Duration.ofMillis(200))
        .multiplier(2.0)
        .includes(ResourceAccessException::class.java)
        .build(),
)

retryTemplate.execute { paymentClient.getPayment(paymentId) }
```

**ARC-8** — Long-running work — a consumer, a socket, a scheduler of its own — starts on `ApplicationReadyEvent` and stops in `@PreDestroy`.

**ARC-9** — A bean is one instance shared by every request thread. A field that changes after construction is a thread-safe type — `AtomicReference`/`AtomicLong`, `ConcurrentHashMap`, or a `@Volatile` flag that one thread writes — never a plain `var`, `mutableListOf()` or `mutableMapOf()`, and a read-check-write on it goes through the type's atomic operation (`compute`, `updateAndGet`, `putIfAbsent`). Data of one request never lives in a bean field: pass it as a parameter. A handle assigned once in the start callback and closed in `@PreDestroy` (ARC-8) may stay a `lateinit var`; one that is reassigned later, on a reconnect, is `@Volatile`. State that every instance of the service must agree on lives in the database or Redis ([TX-11](transactions.md#4-lock-selection)), not in memory.

✅ `private val failing = AtomicBoolean(false)` — ❌ `private var failing = false` · `private val membersById = mutableMapOf<UUID, Member>()`

**ARC-10** — A time-of-day cron — an `@Scheduled(cron = …)` that fires at a wall-clock time — declares the application time zone: `@Scheduled(cron = "0 0 3 * * *", zone = "\${app.time-zone}")`.

## 6. Entity change logging

**ARC-11** — An entity state-change method (`update()`, a state transition, `delete()`) logs the fields it assigns, at their current value, at INFO right after mutating. It is a developer-facing application log, separate from any DB audit log and not replaceable by it. The entity cannot tell which path called it, so its line is always INFO. A path that changes an unbounded number of rows (an expiry job, a batch import) therefore does not loop over entity methods: it runs a bulk DML ([PER-39](persistence.md#9-cascade-and-bulk-delete)) and logs one INFO summary line with counts and, only when bounded, ids (KTR-7). Looping over entity methods is fine for a bounded set — one page or chunk.

| Topic | Rule |
|---|---|
| Inherit logger | Inherit it from the entity base class (e.g. a `BaseTimeEntity` that extends `Logger`). No `companion object : Logger()` on the entity |
| Message format | `"{Entity} {action}: id=$id, <fields this method assigns>"` — `id=$id` always first, then the assigned fields in declaration order (the leading `{Entity} {action}` is for grep) |
| List only what changed | Never reflection-dump the full state, and no exclusion patches (blocking annotations, `snapshot()` overrides) — list each assigned field explicitly |
| Sensitive fields | Log the fact only, never the value (`"Member password updated: id=$id"`) |
| Large collections and binary | Log a summary, not the contents — e.g. a `count`/`cardinality`, never a `List` that can hold tens of thousands of elements or a `ByteArray` |
| Associations | By id (`orderId=${order.id}`; another domain's row is already an id field, [PER-21](persistence.md#6-entity-mapping)) — interpolating the entity triggers LAZY initialization and N+1. A collection by its count (`itemCount=${items.size}`, only when the method already loaded it) or the id of the element it adds or removes (`itemId=${item.id}`) — never an id list, which initializes a LAZY collection and is unbounded |
| Mutation in a private helper | List what the helper assigns at the call site (e.g. `Order.clearItems()`); do not move the log into the helper (the action phrase differs per caller) |
| Constant assignments | Omit fields whose value is a constant for that method — the action phrase already carries it (`Member.delete(now)` → `deletedAt` only; `Order.reopen()` → `id` only). The transition's primary field stays even when constant (`Order.hold()` → `status=ON_HOLD`) |
| No-op guard placement | An early return on the state-change method's first line, not an `if` at the call site — the compared value is the entity's own (`Product.update`). When the guard must also skip event publishing or a return value, the service owns it |
| Rejection or failure | No duplicate logging in the entity — throw a named exception and `GlobalExceptionHandler` logs it. Guards (`throw`) come before the mutation, so only the success path is logged |
| Not covered | ① a heartbeat `touch()` ② a progress advance with no status transition (log only when `status` changes) — the row itself holds the progress value |

[Example](examples/architecture.md#arc-11--entity-change-logging)

**ARC-12** — A Service does not log again a change its entity's state-change method already logged (ARC-11).

## 7. Kotlin rules in a Spring project

The `kotlin-conventions` rules hold in every Kotlin project. In a Spring Boot project the conditions below decide how each one applies.

| Kotlin rule | In a Spring project |
|---|---|
| KTS-3 | Method order follows SVC-25 and SVC-26 |
| KTS-4 | In a Service or Command, `requireNotNull` and the stdlib `require`/`check`/`error` appear only where the failure-forms table of [service §5](service.md#5-exceptions-and-failure-forms) allows them; a null branch the table does not allow becomes a named domain exception. In test support classes, other test infrastructure, utils and repository tests they are free. A test class takes `@Autowired lateinit var` fields (TST-2); field injection stays test-only (ARC-4) |
| KTS-9 | The enum mappers list every case the same way (SVC-32) |
| KTS-10 | Two more pairs form one unit and share a file: a `@Configuration` with the `@ConfigurationProperties` `data class` it binds; a `@SpringBootApplication` with `fun main`. Command, Result, Request and Response files sit at their directory root, one class per file, no subfolders: `service/command/{Action}{Entity}Command.kt` and `{Action}{Entity}Result.kt`, `controller/rest/{Action}{Entity}Request.kt` and `{Action}{Entity}Response.kt` — ❌ `service/command/order/OrderCommands.kt` |
| KTS-11 – KTS-13 | API descriptions keep being written: `@field:Schema(description=…)` and `@Parameter(description=…)` (CTL-9). The KDoc of an `@EntityGraph` under PER-5 or of a `@Lazy` under SVC-24 names only the current constraint and behavior. Exception messages follow SVC-15 and entity log lines ARC-11 |
| KTS-14 | A DTO is an inner class with duplication allowed (SVC-6, CTL-5), and its package (`controller/rest/`, `service/command/`) states its role. A bean name ending in `*Template` or `*Executor` gets the same test under SVC-35 (❌ `ProductImageCacheTemplate` → ✅ `ProductImageCache`) |
| KTD-1 | The parameter object of pattern (b) is a Command, Request or Result |
| KTD-2 | A controller's authenticated-principal parameter (e.g. `authUser: AuthUser`) stays even when the body never reads it: it is the 401 contract, not plumbing — its `HandlerMethodArgumentResolver` throws when the principal is absent |
| KTD-3 · KTD-4 | A `Custom*RepositoryImpl` follows PER-6 and PER-11 for its QueryDSL predicate assembly instead |
| KTD-6 | A name Spring fixes is not measured: a Spring Data derived query, and the `With…` qualifier SVC-22 requires |
| KTD-8 | A Spring or Jackson function counts as one the project already uses; a new util is placed by ARC-3 |
| KTD-9 | These shapes stand with one implementation: Spring Data repositories, `Custom*Repository` + `Custom*RepositoryImpl` (PER-2), OpenFeign client interfaces, and an interface that removes a bean cycle instead of `@Lazy` (SVC-24) |
| KTR-5 | The clock is a bean. The test support replaces it with one mutable test clock (TST-28). An entity takes the time as a parameter (PER-28). Auditing timestamps filled by `AuditingEntityListener` use a `DateTimeProvider` backed by the same clock |
| KTR-7 | A 4xx is logged as SVC-18 says and an entity's state change as ARC-11 and ARC-12 say; the central exception handler is `GlobalExceptionHandler`. A module that runs Flyway also sets `org.flywaydb: INFO` |
| KTR-10 · KTR-11 | Compensation after a failed external call follows TX-7 |
| KTR-16 | The DTO is a Command or Result, and the caller that drives the writer is the controller |
| KTT-8 | A Command's `init {}` checks are one such table (COV-5). Duplicate verification is judged by COV-9 and the regression signal by COV-10 |
