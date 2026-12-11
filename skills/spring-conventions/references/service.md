# Service Layer Conventions

**Owns:** Service method signatures, Command/Result mapping, validation, exceptions and failure forms, cross-domain access and communication, method order, writes and idempotency, enum layers, bean roles, Spring events, and message consumers. **Read when:** Editing a Service, a Command/Result, an enum mapper, an event listener, a message consumer, or a domain dependency.

## 1. Hard Rules

| ID | ⚠ | Rule | Detail |
|---|---|---|---|
| SVC-1 |  | Read the callers, tests and dependents of a Service or Entity before changing it | — |
| SVC-2 | ⚠ | Internal entity-returning methods are named bare `getEntity`/`findEntityBy…`/`listEntitiesBy…`; a qualifier only disambiguates | [§2](#2-method-signatures) |
| SVC-3 |  | A Service takes a Command and returns a `*Result` (or an entity to another Service), never a Response | [§2](#2-method-signatures) |
| SVC-4 |  | Multiple results are wrapped in a `List*Result`/`Page*Result`, never a raw `List<*Result>` | [§2](#2-method-signatures) |
| SVC-5 |  | No raw entity-field value as a public return | [§2](#2-method-signatures) |
| SVC-6 |  | DTOs a Command or Result uses are its own inner data classes; duplicate a shape, never extract it | [§3](#3-command-and-result) |
| SVC-7 |  | Entity types are never Command/Result field types; an entity appears only as a `from(entity)` parameter | [§3](#3-command-and-result) |
| SVC-8 |  | Conversions: `request.toCommand(…)`, `command.toEntity()`, `Result.from(entity)` | [§3](#3-command-and-result) |
| SVC-9 |  | Validation prefixes: `check*` throws, `verify*` returns a result, `is*`/`can*`/`has*` return Boolean; no `validate*` | [§4](#4-validation) |
| SVC-10 |  | Structural validation in `Command.init {}` through `requireValid`, business validation in a private `check*` | [§4](#4-validation) |
| SVC-11 |  | A not-found check over requested ids reports every missing id | [§4](#4-validation) |
| SVC-12 |  | A `resolve*` that crosses a service boundary carries a KDoc naming the callee and is never folded into a chain | [§4](#4-validation) |
| SVC-13 | ⚠ | The scope key of a row-scoped operation comes from the authenticated principal, never from a field the client fills; a row outside the caller's scope is the domain's 404 | [§4](#4-validation) |
| SVC-14 |  | A Command checks in `init {}`, through `requireValid`, the length of every `String` bound for a column and the size of every collection | [§4](#4-validation) |
| SVC-15 | ⚠ | Exception messages are English | [§5](#5-exceptions-and-failure-forms) |
| SVC-16 |  | A Service throws only its own domain's named exceptions with a domain `ErrorCode` (a Command's structural check: SVC-17) | [§5](#5-exceptions-and-failure-forms) |
| SVC-17 |  | Failure forms follow the table: `requireValid` for a Command's structural check, a named domain exception for a business failure, `requireNotNull` only for internal invariants; no stdlib assert or generic exception in Service/Command | [§5](#5-exceptions-and-failure-forms) |
| SVC-18 |  | A 4xx is logged without its stack trace, message built inside the lambda; a 5xx keeps the trace | [§5](#5-exceptions-and-failure-forms) |
| SVC-19 |  | Between deployables a call the caller waits on is an HTTP client call and a state change the caller does not wait for is a `*Message` over the message broker; domains inside one deployable follow SVC-20 | [§6](#6-cross-domain-access) |
| SVC-20 |  | Between domains of one deployable: compose outputs in the inbound adapter, inject another domain's Service only to use its answer, publish an event when a state change affects another domain; asking and telling are decided by the caller's outcome, not the return type | [§6](#6-cross-domain-access) |
| SVC-21 |  | Never inject another domain's Repository; call its Service (listed exceptions) | [§6](#6-cross-domain-access) |
| SVC-22 |  | A qualified entity-returning variant exists only for a different fetch graph or an extra check, and its name says which | [§6](#6-cross-domain-access) |
| SVC-23 |  | Choose the fetch strategy from the caller's access pattern; traversal outside the transaction or in a loop is always a fetch join | [§6](#6-cross-domain-access) |
| SVC-24 |  | Never `@Lazy` to break a bean cycle; move the unnatural edge | [§6](#6-cross-domain-access) |
| SVC-25 |  | Public methods in CRUD order; state transitions and other actions come last | [§7](#7-method-order) |
| SVC-26 |  | Private methods after public: checks, then step methods in call order, then conversions; `companion object` last | [§7](#7-method-order) |
| SVC-27 |  | Persist a collection with one `saveAll`, never `save` in a loop | [§8](#8-writes-duplicates-and-idempotency) |
| SVC-28 |  | An insert of an entity that carries data, guarded by a UNIQUE constraint, runs inside `translateUniqueViolation`, which raises the domain's 409 exception | [§8](#8-writes-duplicates-and-idempotency) |
| SVC-29 |  | Re-creating an existing link (a join row with no data of its own) succeeds without change through one `INSERT … ON CONFLICT DO NOTHING`; removing a missing link is a 404 | [§8](#8-writes-duplicates-and-idempotency) |
| SVC-30 |  | A handler of redeliverable messages is idempotent | [§8](#8-writes-duplicates-and-idempotency) |
| SVC-31 |  | Enum layers follow the boundaries the enum crosses; never merge the entity enum with the service enum | [§9](#9-enum-layer-separation) |
| SVC-32 |  | Enum mappers are `{Domain}EnumMapper`/`{Protocol}EnumMapper` with an `else`-less `when` and `to{Layer}{Type}` names | [§9](#9-enum-layer-separation) |
| SVC-33 |  | An unknown external code is skipped with a WARN log, never stored or thrown (an `@Enumerated` column: PER-45) | [§9](#9-enum-layer-separation) |
| SVC-34 |  | `@Service` only for a transactional domain use-case entry point; a flow with an outbound call is a `*Facade`; other beans are `@Component` with a role suffix | [§10](#10-service-vs-component) |
| SVC-35 |  | Drop a bean's suffix and keep it only if what remains is not a usable name | [§10](#10-service-vs-component) |
| SVC-36 |  | A listener that must commit with the publisher is a synchronous `@EventListener`; one that may run after commit is `AFTER_COMMIT` and writes through `inNewTx` | [§11](#11-spring-events) |
| SVC-37 |  | The publishing domain owns the event class; the affected domain owns a thin listener that delegates to its own Service | [§11](#11-spring-events) |
| SVC-38 |  | An event carries ids plus the data its listeners need; never an entity, an `@Embeddable`, an entity-inner enum or the authenticated principal object | [§11](#11-spring-events) |
| SVC-39 |  | An `AFTER_COMMIT`/`BEFORE_COMMIT` `@TransactionalEventListener` sets `fallbackExecution = true`; an `AFTER_ROLLBACK`/`AFTER_COMPLETION` one never does | [§11](#11-spring-events) |
| SVC-40 |  | Listener methods are `on{Event}`; the publisher field is `applicationEventPublisher` | [§11](#11-spring-events) |
| SVC-41 | ⚠ | A message whose loss leaves another deployable inconsistent goes through a transactional outbox or a named reconciliation job; any other publish is marked best-effort | [§11](#11-spring-events) |
| SVC-42 |  | A failed message is redelivered up to the maximum attempts, then dead-lettered; a periodic snapshot may be acked and dropped | [§12](#12-message-consumers) |
| SVC-43 |  | A DTO carried by a message broker is `*Message`; an in-process Spring event is `*Event` | [§13](#13-transport-dto-suffix) |
| SVC-44 |  | `*Message` names are verb-first; `*Event` names are past participles | [§13](#13-transport-dto-suffix) |
| SVC-45 |  | A new ErrorCode is its prefix's highest number + 1; removed numbers are never reused or closed up | [§14](#14-errorcode-numbering) |
| SVC-46 |  | Each service module registers its own code for a shared concept unless `CommonErrorCode` already covers it | [§14](#14-errorcode-numbering) |

Service code also follows the cross-cutting rules: logging ([KTR-6](../../kotlin-conventions/references/runtime.md#3-logging), [logging](../../kotlin-conventions/references/runtime.md#3-logging)), single-use intermediates ([KTD-1](../../kotlin-conventions/references/design.md#2-single-use-intermediates)) and the plain option ([ARC-5](architecture.md#4-prefer-the-plain-option)). Transaction boundaries, external calls and locks are TX rules in [transactions.md](transactions.md).

## 2. Method signatures

Services live in `service/*.kt`, Commands and Results in `service/command/*.kt`. A Service owns business logic, transactions and validation.

**SVC-2** — An entity-returning method that another Service calls drops the domain noun, because the receiver already carries it: bare `getEntity`/`findEntityBy…` for one row, `listEntitiesBy…`/`getEntities` for several. `get*` throws the owning domain's not-found exception when the row is absent; `find*` returns null. A qualifier appears only to disambiguate (`getEntityWithItems`, `getActiveEntity`; [SVC-22](#6-cross-domain-access)). These methods are internal: a Controller never calls them, and each is `@Transactional(readOnly = true)` ([TX-1](transactions.md#2-transaction-boundaries)), which joins the caller's transaction when one is open. ✅ `getEntity(id): Order` ❌ `getOrderEntity(id)`

**SVC-3** — A Service accepts a Command and returns a `*Result`, never an Entity or a Response. The one exception is the internal entity-returning method of SVC-2.

| Return type | Use case | Example |
|---|---|---|
| `*Result` | Single item to the Controller | `getOrder(cmd): OrderResult` |
| `List*Result` (wrapper) | Multiple items to the Controller | `listOrders(cmd): ListOrderResult` |
| `Page*Result` | Paginated items to the Controller | `pageOrders(cmd): PageOrderResult` |
| Entity (bare `Entity`/`Entities`, no domain noun) | Internal Service-to-Service only; never from a Controller (SVC-2) | `getEntity(id): Order`, `listEntitiesByIds(ids)` |
| `Unit` | Side effect only | `deleteOrder(cmd)` |

**SVC-4** — Never return a raw `List<*Result>`; wrap it. The wrapper declares its own inner DTO and never reuses another `*Result` as its element type (SVC-6 — duplicate even when the shapes match):

```kotlin
// ✅ the wrapper Result declares its own nested DTO (siblings may redeclare the same shape)
// the entity is imported as `OrderEntity` so the nested DTO keeps the plain name (KTS-14)
data class ListOrderResult(val orders: List<Order>) {
    data class Order(val id: UUID, val memberId: UUID)
    companion object { fun from(orders: List<OrderEntity>) = ListOrderResult(orders.map { Order(id = it.id, memberId = it.memberId) }) }
}
// ❌ reusing OrderResult as the element type
data class ListOrderResult(val orders: List<OrderResult>)
```

**SVC-5** — A public Service method never hands back a bare value pulled from entity fields (`List<BigDecimal>`, `List<UUID>`, a `Map`, a scalar). The correct form depends on what the caller needs: (a) the related **entity** across domains → return it through bare `getEntity`/`listEntitiesBy…` (SVC-2) and let the caller extract; (b) a **projection or view** → wrap it in a `*Result`. A bare value is the right return for a computed `Boolean`, count or intersection; ids or counts a mutating command produces (`deleteByOrderId(orderId): Long`, `startSession(memberId): UUID`); and any `*Result`-wrapped return (the rule targets the public return type, not internals).

```kotlin
// ❌ raw field projection
fun listPricesByIds(ids: List<UUID>): List<BigDecimal> = repo.listPricesByIds(ids)

// ✅ the caller needs the entity → return it; the caller does .map { it.price }
fun listEntitiesByIds(ids: List<UUID>): List<Product> = ...
// ✅ a projection for a response → wrap it
fun listItemIds(orderId: UUID): ListOrderItemIdsResult = ListOrderItemIdsResult(repo.findItemIds(orderId))
```

## 3. Command and Result

```
Request.toCommand() → Command → Service → Result.from(Entity) → Response.from(Result)
```

| Layer | Location | Naming | Purpose |
|---|---|---|---|
| Request/Response | `controller/rest/*.kt` | `{Action}{Entity}Request/Response` | HTTP contracts |
| Command/Result | `service/command/*.kt` | `{Action}{Entity}Command/Result` | Business DTOs |
| Query | `repository/query/*.kt` | `{Action}{Entity}Query` | Repository input |
| Entity | `entity/*.kt` | `{Entity}` | Persistence |

File placement — one class per file at the `service/command/` root — follows [KTS-10](../../kotlin-conventions/references/style.md#4-files).

**SVC-6** — DTOs a Command or Result uses are its own inner data classes. When two files need the same shape, each declares its own copy; never extract a shared DTO and never reuse another `*Result` as a field or element type. The Request/Response counterpart is [CTL-5](controller.md#4-request-and-response-dtos).

When several operations enforce the same domain decision, put that decision in its owning domain and let each operation map its own contract to it. For example, the file domain can decide which session uploads are missing or outside the allowed path. Each caller still owns its error response and validation order.

**SVC-7** — `@Entity`, `@Embeddable` and entity-inner enum types are never Command/Result field types: use an inner DTO and the service-layer enum (duplication allowed). An entity import appears only as the parameter of a `companion object { fun from(entity: Xxx) }` factory. The controller-side rule is [CTL-6](controller.md#4-request-and-response-dtos).

```kotlin
// ❌ an @Embeddable and an entity-inner enum leaking into a Command (Address here is the entity type)
data class CreateOrderCommand(val shippingAddress: Address, val status: Order.Status)
// ✅ own inner DTO + service-layer enum — the name stays `Address` (the declaring class differs,
//    so nothing collides); filler suffixes such as `AddressInput`/`AddressDto` are forbidden (KTS-14)
data class CreateOrderCommand(val shippingAddress: Address, val status: OrderStatus) {
    data class Address(val street: String, val zipCode: String)
}
```

**SVC-8** — Each conversion has one fixed place:

| Conversion | Method | Location |
|---|---|---|
| Request → Command | `request.toCommand(…)` | `*Request` (controller) |
| Command → Entity | `command.toEntity()` | `*Command` |
| Entity → Result | `Result.from(entity)` | `*Result` companion |
| Result → Response | `Response.from(result)` | `*Response` companion |

## 4. Validation

**SVC-9** — The prefix states what a validation method does:

| Prefix | Behavior | Return |
|---|---|---|
| `check*` | Throws a domain exception on failure | `Unit` |
| `verify*` | Returns the validation result as an object, never throws | `Verify*Result` |
| `is*` / `can*` / `has*` | Boolean predicate | `Boolean` |

Forbidden: the `validate*` prefix (its meaning overlaps `check*` and `verify*`); a `check*` that returns `Boolean`; a `verify*` that returns `Unit` and throws (rename it `check*`). Example: [SVC-9](examples/service.md#svc-9--validation-method-naming).

**SVC-10** — Structural validation (required, length, format, empty collection) lives in `Command.init {}`, written with the shared `requireValid(condition) { "message" }` ([SVC-17](#5-exceptions-and-failure-forms)). Business validation (entity existence, permissions, state) lives in a private Service `check*()` and throws a named domain exception. Validation that returns a result to the caller (token validity) is a public Service `verify*()`.

**SVC-11** — A check of "which requested ids were not found" collects **every** missing id with `requested - found.map { it.id }.toSet()` and throws the domain's named exception ([SVC-16](#5-exceptions-and-failure-forms)) with all of them. It never throws on the first miss, because the client must learn every bad id in one round trip. The idiom is the rule; it is not extracted into a shared util, because each domain throws a different exception. Example: [SVC-10 · SVC-11](examples/service.md#svc-10--svc-11--structural-checks-and-every-missing-id).

**SVC-12** — The `resolve*` prefix says nothing about cost: it spans pure in-memory computation (`resolveThumbnail`) and remote round trips (`MemberReader.resolveMembers` calls another service per page). A `resolve*` that crosses a service boundary therefore carries a one-line KDoc naming the callee — the summary trigger of [KTS-11](../../kotlin-conventions/references/style.md#5-comments-and-kdoc) — not a line comment. Its call site never folds it into a `.let {}` chain, so the remote call stays visible ([KTD-1](../../kotlin-conventions/references/design.md#2-single-use-intermediates)).

**SVC-13** — A row-scoped operation reads or changes only the rows inside the caller's scope: the caller's own rows, or those of the group or tenant the caller belongs to. The scope key — the owner, group or tenant id — comes from the authenticated principal (`request.toCommand(authUser.id)`, [CTL-1](controller.md#2-endpoint-signatures)), never from a body field, a query parameter or a path segment, which the client fills with any id it likes. The Service applies the key where the row is read: a list or page read carries it as a filter of the `*Query`, and a single read or a write checks it in a private `check*`. A row outside the scope raises the domain's `*NotFoundException` — the answer for a row that does not exist, so the response never confirms that the id is real ([COV-1](test-coverage.md#2-controller-coverage)). An owner id the client does send is legitimate only where the caller may act on other people's rows — an `/api/v1/admin` endpoint ([CTL-22](controller.md#8-restful-api-design)) or a permission-gated one — and there it is an ordinary filter, with the permission as the gate.

❌ `@RequestParam memberId: UUID` → `PageOrderCommand(memberId = memberId, …)` (any member pages any member's orders) — ✅ `authUser: AuthUser` → `PageOrderCommand(memberId = authUser.id, …)`

**SVC-14** — Every `String` a Command carries to a column is checked in `init {}` against that column's length, and every collection against a maximum size, so an oversized input is a 400 (`requireValid`, [SVC-17](#5-exceptions-and-failure-forms)) instead of a `DataIntegrityViolationException` (500) or a query with tens of thousands of bind parameters. The length is the entity's constant, the one its `@Column(length = …)` uses ([PER-20](persistence.md#6-entity-mapping)), so the check and the column cannot drift. A `text` column and an id list still get a limit — the largest value the feature means to accept, a `companion object` constant of the Command. Which service enforces a limit is [CTL-17](controller.md#6-validation). A machine-sent wire DTO's display strings are cut to the length instead ([CTL-31](controller.md#13-shared-module-wire-dto-mapping)); a user's request is rejected, never cut.

```kotlin
data class CreateOrderCommand(val memo: String?, val items: List<Item>, val memberId: UUID) {
    init {
        requireValid(memo == null || memo.length <= Order.MEMO_LENGTH) { "memo is longer than ${Order.MEMO_LENGTH} characters" }
        requireValid(items.size in 1..MAX_ITEMS) { "items must hold 1 to $MAX_ITEMS entries" }
    }

    companion object { const val MAX_ITEMS = 100 }
}
```

## 5. Exceptions and failure forms

**SVC-15** — A thrown exception's `message` is English; comments stay Korean ([style §5](../../kotlin-conventions/references/style.md#5-comments-and-kdoc)). ❌ `throw OrderNotFoundException("<Korean text>")`

**SVC-16** — A Service throws only its own domain's exceptions: the order Service never throws `PaymentNotFoundException`, because a cross-domain exception reference is a layer-boundary violation. Every throw of a business failure uses a named domain subclass (`OrderNotFoundException : EntityNotFoundException`) with a domain-specific `ErrorCode`; generic shared codes (`CommonErrorCode`) and an `ENTITY_NOT_FOUND` code are forbidden there. The one shared code the Service layer raises is `CommonErrorCode.INVALID_PARAMETER`, through `requireValid` in a Command's structural check (SVC-17).

The hierarchy lives in a shared module: `BusinessException : RuntimeException` (the base, carrying an `ErrorCode`) → `EntityNotFoundException` (resource missing) or `InvalidValueException` (bad input) → the domain subclass. Each module has its own `ErrorCode` enum implementing the shared `ErrorCode` interface, plus a `CommonErrorCode` for shared concepts raised by the shared global exception handler ([SVC-46](#14-errorcode-numbering)); each service adds a thin `@RestControllerAdvice` subclass of that handler. ErrorCode numbering: [SVC-45](#14-errorcode-numbering).

The default shape; a project may already have its own equivalent — use that:

```kotlin
interface ErrorCode { val type: String; val statusCode: Int; val message: String }

open class BusinessException(val errorCode: ErrorCode, override val message: String, cause: Throwable? = null) :
    RuntimeException(message, cause)
```

**SVC-17** — The failure decides the form:

| Failure | Form |
|---|---|
| A Command's structural check fails — a required value, a length, a range, a format ([SVC-10](#4-validation), [SVC-14](#4-validation)) | `requireValid(condition) { "<what is wrong>" }` — the shared `InvalidValueException` with `CommonErrorCode.INVALID_PARAMETER` (400) |
| A business rule fails — existence, state, permission, a duplicate | Named domain exception (SVC-16) |
| An internal invariant no caller input can reach (a loaded relation that must exist) | `requireNotNull(x) { "<context>" }` |
| Configuration or wiring validated while the context boots (a cookie generator's `init`, deriving a public key from configured key material) | `check`/`error` allowed — the failure stops startup, so no `ErrorCode` or HTTP status reaches a client |
| Anything else in a Service or Command | Forbidden: the stdlib `require`, `check`, `checkNotNull`, `error`, throwing `IllegalArgumentException`/`IllegalStateException`/`UnsupportedOperationException`, and constructing `BusinessException`/`InvalidValueException` directly |

`requireValid` is one shared function and not the stdlib `require`: `require` throws `IllegalArgumentException`, and answering that type with a 400 would also turn a library's or a bug's `IllegalArgumentException` into a client error. A client reads which check failed from the response's `message`; a failure a client must branch on is a business failure with a code of its own. The default shape; a project may already have its own equivalent — use that:

```kotlin
inline fun requireValid(value: Boolean, lazyMessage: () -> String) {
    if (!value) throw InvalidValueException(errorCode = CommonErrorCode.INVALID_PARAMETER, message = lazyMessage())
}
```

A utility class may `require` its programmer preconditions.

**SVC-18** — A 4xx is logged as one line without its stack trace: `logger.warn { … }`, never `logger.warn(e) { … }`, with the message built inside the lambda (`{ summaryOf(e, request) }`, not a pre-built `val`). A 5xx keeps the trace. A reactive gateway's global error handler follows the same split.

Example: [SVC-16 · SVC-17](examples/service.md#svc-16--svc-17--exception-declaration).

## 6. Cross-domain access

A *deployable* is one application that is built, deployed and run on its own (`app-service`, `account-service`); a *domain* is one `<domain>` package inside a deployable (`user`, `group`, `board`).

**SVC-19** — The boundary decides the means of communication, and between deployables the caller's wait decides the transport:

| Boundary | The need | Means |
|---|---|---|
| Domain ↔ domain, same deployable | A state change that affects the other domain | In-process `*Event` (SVC-20) |
| Domain ↔ domain, same deployable | The other domain's answer | The other domain's Service (SVC-20) |
| Deployable ↔ deployable | The caller waits on the outcome — a read, or a command whose result the caller returns or whose failure must reach the caller | HTTP client `*Client` ([CLI-1](client.md#2-feign-clients)) |
| Deployable ↔ deployable | The caller tells the other deployable to act and neither its response nor its own commit waits for it | `*Message` over the message broker ([SVC-43](#13-transport-dto-suffix)) |

Between deployables the test in one line: **would the caller's own result be wrong, or have to roll back, if the other side has not finished yet?** Yes → HTTP: a guard check, a lookup, a copy, move or delete whose result the end user receives, an upload that returns ids, an all-or-nothing sync. No → a broker message the other deployable consumes idempotently ([SVC-30](#8-writes-duplicates-and-idempotency)) and redelivers on failure ([SVC-42](#12-message-consumers)): best-effort cleanup, a computation whose result comes back later, a follow-up resource created after the caller's own commit. A state-changing HTTP call whose result the caller discards, or whose failure it swallows, is telling in HTTP clothes — it fails when the other side is down and leaves the two sides inconsistent, so send it as a message. A third-party system outside the organization (a payment gateway, a mail provider) is not a deployable of the system: call its API as it requires. Every such call — to another deployable or a third party — is made from a Facade, a listener or the controller gate, never from a Service ([TX-5](transactions.md#3-external-calls-and-compensation)).

**SVC-20** — Between domains of one deployable, take the first row that fits:

| # | The need | Form |
|---|---|---|
| 1 | Several domains' data gathered into one output (a response, a Command) | The inbound adapter calls each domain's Service and composes the Results ([CTL-30](controller.md#12-thin-controller), [CTL-28](controller.md#10-non-http-inbound-adapters)); each Service reads only its own domain |
| 2 | A Service's own logic uses another domain's answer — a lookup, a precondition check, a generated id | Inject that domain's Service and call it (never its Repository, SVC-21) |
| 3 | A state change in one domain (create, update, delete, transition) affects another domain — its data, or a side effect such as a notification, an external call or a cache eviction — and the changing domain does not use the outcome | The changing domain publishes an `*Event`; the affected domain handles it in its own listener ([§11](#11-spring-events)). The publisher never injects the affected domain's Service for this |

The test in one line: **asking** another domain → inject; **telling** it → event; **decorating** an output → adapter. The caller's outcome decides which one a call is, not the return type. A call made *after* the Service changed its own state, whose result the Service discards, is telling (row 3). A call made *before* the Service's own writes, whose exception stops the Service — a precondition check, a one-time-use gate — is asking (row 2) even when it returns `Unit`; an event there would move the gate after the writes. An effect the request promised and that must stay out of the transaction, such as deleting stored files after commit, is a step of a Facade ([TX-6](transactions.md#3-external-calls-and-compensation)), not a row 3 violation. Following these rows keeps most bean cycles from forming ([SVC-24](#6-cross-domain-access)).

```kotlin
// ✅ row 2 — creating a group needs the owner's answer: is the user active?
val owner = userService.getActiveEntity(command.ownerId)
// ✅ row 3 — the board domain reacts to the new group; GroupService never injects BoardService
applicationEventPublisher.publishEvent(GroupCreatedEvent(groupId = group.id, ownerId = owner.id, name = group.name))
// ❌ row 3 written as an injection — the return value is unused, so this is telling, not asking
boardService.createDefaultBoard(CreateDefaultBoardCommand(groupId = group.id))
```

Example: [SVC-19 · SVC-20 · SVC-36 · SVC-37](examples/service.md#svc-19--svc-20--svc-36--svc-37--cross-domain-communication).

| Dependency | Allowed |
|---|---|
| A Service → B Service | ✅ only to use B's answer (SVC-20 row 2) |
| A Service → B Repository | ❌ (SVC-21; exceptions in [§6.2](#62-repository-access-exceptions)) |
| A Service throws B's exception | ❌ ([SVC-16](#5-exceptions-and-failure-forms)) |
| A Service → B Entity via `B.getEntity()` | ⚠️ internal only ([SVC-2](#2-method-signatures)) |

**SVC-21** — A Service never injects another domain's Repository; it calls that domain's Service. The only classes that may inject other domains' repositories are listed in [§6.2](#62-repository-access-exceptions).

**SVC-22** — A qualified entity-returning variant exists for two things only: a different fetch graph (`getEntityWithItems`, `getEntityWithPayments`) or an encapsulated extra check (`getActiveEntity`, which also drops the soft-deleted row an own-PK read returns — [PER-35](persistence.md#8-soft-delete)). The method name says which; a KDoc does not explain the fetch graph or the check ([KTS-11](../../kotlin-conventions/references/style.md#5-comments-and-kdoc)).

Example: [SVC-2 · SVC-21](examples/service.md#svc-2--svc-21--cross-domain-entity-returning-method).

### 6.1 Fetch strategy

**SVC-23** — Choose the fetch strategy from the caller's access pattern:

| Caller access pattern | Strategy |
|---|---|
| Base fields only | Derived query (`findBy*`) |
| Related-entity fields, inside the transaction and outside a loop (`entity.relation?.field`) | Fetch join (Custom Repository QueryDSL) |
| Traversal outside the transaction boundary, or inside a loop, `forEach` or `groupBy` | **Always** a fetch join (avoids `LazyInitializationException` and N+1) |
| Only the related entity's FK | Load the full entity and extract the FK in the Service; use [PER-4](persistence.md#2-query-construction) to decide when a projection is justified |

```kotlin
// ✅ needs related-field access → a dedicated fetch-join method
@Transactional(readOnly = true)
fun getEntityWithItems(orderId: UUID): Order =
    orderRepository.findWithItems(id = orderId) ?: throw OrderNotFoundException(orderId)
// ❌ plain getEntity, then lazy traversal outside the transaction → LazyInitializationException / N+1
orderService.getEntity(orderId).items.size
```

### 6.2 Repository-access exceptions

Only these kinds of class may inject other domains' repositories (SVC-21). Every other class follows SVC-21 unchanged.

| Class | Why |
|---|---|
| A full-reset service (data wipe) | A full data wipe crosses every table, so no domain Service can express it |
| A sample-data seeder gated by `@Profile("local")` (or `local`/`dev`/`test`) | Fills fixtures across domains; it never runs in the `prod` profile |
| A boot seeder that writes system defaults once at `ApplicationReadyEvent` | Runs once at startup; never called from a request |

### 6.3 Breaking bean cycles without `@Lazy`

**SVC-24** — Never use `@Lazy` to break a Spring bean cycle (`A→B→A`). Of a cycle's two edges one is natural (the owner validates or references its own data) and the other is unnatural — a lower layer referencing an upper one, a domain minting another domain's token or resource, or one domain bundling another's writes. Move the unnatural edge's responsibility to where it belongs, and one natural edge remains.

| Technique | When | Example |
|---|---|---|
| (1) Move to the side-effect handler | A domain transaction needs a cross-service token or resource → the listener that owns the call mints it after commit | A `MemberEventListener` issues its own internal token for the downstream call |
| (2) Compose in the inbound adapter | A read output is *decorated* with another domain's data → the adapter calls both Services (the default of [SVC-20](#6-cross-domain-access) row 1) | `GroupController` composes the owner through `UserService` |
| (3) Publish a domain event | One domain bundles another's *writes* → publish instead of calling (the default of [SVC-20](#6-cross-domain-access) row 3; listener kind by [SVC-36](#11-spring-events)) | `GroupService.createGroup` publishes `GroupCreatedEvent`; `BoardEventListener` creates the default board in the same transaction |
| (4) Check for a fake cycle | Check whether the back-reference exists at all — with one direction only there is no cycle, so delete the `@Lazy` | A `@Lazy` whose reverse path does not exist |

Do not extract the shared read contract into a small lookup `@Component` (the read-port escape); use (1)–(3). When `@Lazy` is truly unavoidable (a boundary whose split costs too much), its KDoc names the current cyclic dependencies and when the lazy dependency is resolved. The approval rationale and any proposed boundary change stay in decision records, not source comments.

Example: [SVC-24](examples/service.md#svc-24--breaking-a-bean-cycle-without-lazy).

## 7. Method order

**SVC-25** — Public methods follow CRUD order: Create (`create*`/`add*`/`save*`/`copy*`/`signUp`) → Read (`get*`/`list*`/`page*`/`find*`/`exists*`/`count*`) → Update (`update*`/`upsert*`/`move*`/`rename*`) → Delete (`delete*`/`remove*`) → state transitions and other actions (`complete`, `publish`, `cancel`, `verify*`, `check*`, `can*`, `signIn`, `signOut`, …), which are always the last group — the same rule as [CTL-4](controller.md#3-method-order). A Service spanning several sub-domains applies the order within each sub-domain group. No section banner comments ([KTS-3](../../kotlin-conventions/references/style.md#2-baseline)).

**SVC-26** — Private methods follow every public method, in this order: `check*` methods, then step methods in the order the public methods call them ([KTD-3](../../kotlin-conventions/references/design.md#4-method-shape)), then conversions (entity ↔ DTO). The `companion object` is always last in the file.

## 8. Writes, duplicates and idempotency

**SVC-27** — Persist a collection with one `saveAll`, never `save()` in a loop. `SimpleJpaRepository.saveAll` is itself a loop over `save`, so the rule is about intent and readability: one call says the collection is persisted as a batch. JDBC batching needs `hibernate.jdbc.batch_size`, `hibernate.order_inserts`/`order_updates` and non-`IDENTITY` ids; with those unset, `saveAll` also makes N round trips. An FK parent→child batch is two `saveAll` stages. A loop is correct only when each element needs its own transaction, compensation or external call. ❌ `items.forEach { repo.save(it) }` ✅ `repo.saveAll(items)`. Example: [SVC-27](examples/service.md#svc-27--two-stage-saveall).

**SVC-28** — An insert of an entity that carries data of its own (an order item with a quantity), guarded by a DB UNIQUE constraint, runs inside `translateUniqueViolation` (one shared helper), which turns a violation of the named constraint into the domain's 409 exception. A link carries no data and follows SVC-29 instead. The constraint name is a `companion object` constant of the entity (`OrderItem.UNIQUE_ORDER_PRODUCT`; naming per [PER-42](persistence.md#11-migrations)), and the block flushes (`saveAndFlush`, `saveAllAndFlush`, `flush()`) so the violation surfaces inside it. The helper reads the violated constraint from the driver's `PSQLException.serverErrorMessage.constraint`, never from the message text: Hibernate's constraint-name extraction matches the English server message and returns null under a non-English `lc_messages`; the PostgreSQL driver is therefore an `implementation` dependency of the module holding the helper, not `runtimeOnly`. A pre-check (`exists*`) may run first to answer the common case with a clean message, but it never replaces the translation: concurrent requests pass the pre-check together.

The default shape; a project may already have its own equivalent — use that:

```kotlin
inline fun <T> translateUniqueViolation(constraintName: String, conflict: () -> Exception, block: () -> T): T =
    try {
        block()
    } catch (e: DataIntegrityViolationException) {
        val violated = (e.mostSpecificCause as? PSQLException)?.serverErrorMessage?.constraint
        if (violated.equals(other = constraintName, ignoreCase = true)) throw conflict()
        throw e
    }
```

```kotlin
// OrderItem carries a quantity of its own, so adding a product the order already has is a conflict, not a no-op
val created = translateUniqueViolation(
    constraintName = OrderItem.UNIQUE_ORDER_PRODUCT,
    conflict = { OrderItemAlreadyAddedException(command.items.map { it.productId }) },
) {
    orderItemRepository.saveAllAndFlush(command.items.map { OrderItem(order = order, productId = it.productId, quantity = it.quantity, createdBy = command.memberId) })
}
```

**SVC-29** — A link is a join row that carries no data of its own beyond its two references (and audit columns), such as a product–category row. An entity that carries its own data (a quantity, a price, a status) is not a link and follows SVC-28. Re-creating a link that already exists succeeds without change, as one `INSERT … ON CONFLICT DO NOTHING` through native SQL ([PER-18](persistence.md#5-native-sql)). Catching the unique violation cannot return success instead: PostgreSQL aborts the transaction at the failed statement, and the participating `@Transactional` marks it rollback-only, so the commit throws `UnexpectedRollbackException`. Removing a link that does not exist is a 404 `*NotFoundException`.

**SVC-30** — An inbound packet listener, `@TransactionalEventListener` or message-consumer handler that processes externally redeliverable messages is idempotent: dedupe on a natural key or a content hash (`(orderId, payloadHash)`), skip if it exists or upsert, and back it with a DB UNIQUE constraint so a concurrent redelivery loses too. No unconditional append-only `save`. Pure in-process single-shot events are exempt. ❌ `message.items.forEach { repo.save(it) }` ✅ `if (repo.existsBy…(key)) return; repo.saveAll(…)`

## 9. Enum layer separation

**SVC-31** — An enum has as many layers as the boundaries it crosses (§9.1), and the mappers (§9.2) are the only conversion points. Never merge the Entity inner enum into the Service enum, or the reverse — the two layers evolve independently even when their constants are identical. The Entity inner enum (`Order.Status`) never appears in a Command, Result, Request or Response ([SVC-7](#3-command-and-result)).

### 9.1 How many layers

| Shape | Layers | When |
|---|---|---|
| **4-Layer** | Packet · Message · Service · Entity | The enum crosses an external **wire-protocol (packet)** boundary, and therefore the internal message-broker one too |
| **3-Layer** | Message · Service · Entity | The enum crosses the **message broker** between services but never reaches a packet |
| **2-Layer** | Service · Entity | The enum stays inside one service (`OrderStatus`). A shared-module enum the wire already carries is the Service layer itself: commands, results and responses use it directly, and only the Entity enum and its mapper remain |

| Layer | Location | Purpose |
|---|---|---|
| Packet | shared module `packet/type/` | External wire format: `@JsonValue`, numeric codes. Only the protocol adapter module reads this layer |
| Message | shared module `message/type/` | Message-broker transport DTO field type (name-serialized) |
| Service | `{module}/.../enumerate/` | Commands, Results, business logic |
| Entity | Nested inside the `@Entity` class | JPA: `@Enumerated(EnumType.STRING)` |

Names may differ between layers (packet `CANCELLED`, service `CANCELED`).

### 9.2 Two mappers

**SVC-32** — Two mappers split at the packet boundary:

| Mapper | Converts | Owner |
|---|---|---|
| `{module}/.../{domain}/util/{Domain}EnumMapper.kt` | message ↔ service ↔ entity | The domain's module |
| `{protocol-adapter}/.../util/{Protocol}EnumMapper.kt` | packet ↔ message | The protocol adapter module |

Methods are named `to{Layer}{Type}()` — the target layer (`Entity`, `Service`, `Message`, and `Packet` on the protocol side) followed by the converted type's name: `toEntityOrderStatus`, `toServiceOrderStatus`, `toMessageOrderStatus`, `{Protocol}EnumMapper.toPacketOrderStatus`. A new enum domain registers both directions in its own `{Domain}EnumMapper`. Every mapping `when` is exhaustive with no `else` branch, so a constant added or removed on one side is a compile error rather than a silent runtime gap.

The split is why a packet-crossing enum has four layers rather than three: no single module sees both the packet and the entity.

Example: [SVC-31 · SVC-32](examples/service.md#svc-31--svc-32--enummapper).

### 9.3 Unknown external values

**SVC-33** — When an external system hands over a code the enum does not know — in a payload, or as a raw code read back from the database (a JSONB value, a native-query column) — skip that item and log WARN (`Unknown <type> skipped: code=…`). Never store a guessed value and never fail the whole batch. An enum does not add an `UNKNOWN` constant for this. An `@Enumerated` column never reaches this rule: Hibernate fails while loading a row whose value no constant matches, which [PER-45](persistence.md#11-migrations) prevents.

## 10. Service vs Component

**SVC-34** — `@Service` marks a transactional domain use-case entry point. Every other bean or pure function takes the annotation and suffix of its role:

| Category | Annotation | Suffix | Test |
|---|---|---|---|
| Domain use case (transaction boundary) | `@Service` with class-level `@Transactional` ([TX-1](transactions.md#2-transaction-boundaries)) | `*Service` | Entry point for a transactional use case on a domain entity |
| Flow with an outbound call | `@Component` | `*Facade` | Sequences Service calls and outbound calls outside any transaction ([TX-6](transactions.md#3-external-calls-and-compensation)); injects no Repository and carries no `@Transactional` |
| Spring lifecycle and event glue | `@Component` | `*Listener`/`*Handler`/`*Scheduler`/`*Filter`/`*Interceptor`/`*Initializer`/`*Verifier`/`*Runner` | Receives a framework callback (event, packet, broker message, schedule, boot, `preHandle`). A message-broker subscriber is a `*Listener` too, never `*Consumer`. `*Runner` here means a bean driven by a callback; a wrapper that runs something on request (`TransactionRunner`) belongs to the row below |
| External system or library wrapper | `@Component` | The role's own noun: `*Publisher`, `*Broadcaster`, `*Notifier`, `*Store`, `*Lookup`, `*Recorder`, `*Registry`, `*Registrar`, `*Issuer`, `*Reader`, `*Runner`, `*Throttle`, `*Auditor`; `*Template`/`*Executor` only when dropping the suffix leaves no usable name (SVC-35) | Wraps a PostgreSQL feature, Redis, a message broker, an OS API, a thread pool or an external library, or fronts a remote read another service answers (`MemberReader`) |
| External-service HTTP/SSE client | `@Component` / `@FeignClient` | `*Client` | Outbound client calling another service's HTTP or SSE |
| Cross-cutting stateless collaborator | `@Component` | `*Resolver`/`*Strategy`/`*Mapper`/`*Helper`/`*Extractor`/`*Generator` | Stateless collaborator a Service injects and uses |
| Access judgment | `@Component` | `*Policy`/`*Guard` | Answers an access question and nothing else. Never `@Service`, even though the body is domain logic: it owns no transaction and mutates nothing |
| Framework SPI implementation | `@Component` / `@Bean` / `META-INF/services` | The SPI interface's own name | Implements a framework extension point (`Converter`, `ErrorDecoder`, `FunctionContributor`, `HandlerInterceptor`) — the interface dictates the suffix |
| Pure function (no Spring) | (none) | — | A top-level or extension function in a `util/` package, or a stateless `object` there when its functions belong together (`*EmailBuilder`) |

A Strategy, Resolver or Mapper that holds domain logic is still a collaborator a Service injects, so it keeps `@Component` and its role suffix. In a module with no transactions (no `@Transactional` and no JPA) the transaction-boundary test cannot discriminate: judge by role, and treat the bean a controller enters through as the use-case entry point. A pure media-library wrapper (ffmpeg, `ImageIO`) stays `@Component` however much domain vocabulary its method names carry.

**SVC-35** — Drop the suffix and read what is left (the bean-level case of [KTS-14](../../kotlin-conventions/references/style.md#6-filler-suffixes-and-dto-casing)). If the bare noun already names the bean, the suffix was filler: ❌ `OrderCacheTemplate` → ✅ `OrderCache`; likewise `InvoiceGenerator`, `ImageResizer`. Keep `*Template`/`*Executor` only when the bare noun would name **the mechanism instead of the component that drives it** (`AdvisoryLock` reads as the lock itself, not the bean that acquires it), would **collide with a stdlib type** (`Sequence`), or would **carry no meaning alone** (`AtomicRedis`).

Example: [SVC-34 · SVC-35](examples/service.md#svc-34--svc-35--service-vs-component).

## 11. Spring events

An in-process event carries a state change from one domain to the domains it affects ([SVC-20](#6-cross-domain-access) row 3). Event class names follow [SVC-43](#13-transport-dto-suffix) (`*Event` in-process, `*Message` over a broker).

**SVC-36** — Choose the listener by atomicity:

| The affected domain's work | Listener | Runs | When it fails |
|---|---|---|---|
| Must commit and roll back with the publisher | Synchronous `@EventListener` | At `publishEvent`, inside the publisher's transaction | The publisher rolls back too |
| May run once the publisher's write is durable | `@TransactionalEventListener(phase = AFTER_COMMIT, fallbackExecution = true)` | After the publisher commits | The publisher stays committed; only this effect is lost |

An `AFTER_COMMIT` listener is only for an effect the publisher can do without when it fails — one that can be retried or reconciled later (a notification, a cache eviction, a message publish). Its DB writes run in `transactionRunner.inNewTx { }`: a `REQUIRED` boundary opened there joins the committed transaction and never commits ([TX-10](transactions.md#3-external-calls-and-compensation)). Its external calls follow the `AFTER_COMMIT` exception of [TX-5](transactions.md#3-external-calls-and-compensation): only a short call with a configured client timeout runs inline; a slow or unbounded one goes to a Spring-managed executor.

**SVC-37** — The publishing domain owns the event class in its `<domain>/event/` package, named as a fact that already happened ([SVC-44](#13-transport-dto-suffix): ✅ `GroupCreatedEvent` ❌ `CreateBoardEvent`). The affected domain owns the listener in its own `<domain>/event/` package: a `@Component` `*Listener` ([SVC-34](#10-service-vs-component)) that turns the event into a Command and delegates to its own domain's Service, with no business logic of its own — the same thin shape as [CTL-28](controller.md#10-non-http-inbound-adapters). The dependency points one way, from the listener's domain to the event class; the publisher never learns who listens.

**SVC-38** — An event carries the publisher's ids plus the data its listeners need — value fields, the event's own inner data classes and service-layer enums — so no listener calls the publisher's Service back for the same data. It never carries a JPA entity, an `@Embeddable`, an entity-inner enum or the authenticated principal object: pass `actorId` and the fields the listener needs ([SVC-7](#3-command-and-result) holds Commands to the same rule). This holds for a synchronous listener too.

```kotlin
// ✅ ids + the data listeners need, in the event's own inner data class
data class GroupDeletedEvent(val groupId: UUID, val actorId: UUID, val members: List<Member>) {
    data class Member(val userId: UUID, val role: GroupRole)
}
// ❌ the entity ties every listener to the group domain's structure
data class GroupDeletedEvent(val group: Group)
```

**SVC-39** — An `AFTER_COMMIT` or `BEFORE_COMMIT` `@TransactionalEventListener` sets `fallbackExecution = true`. Without it, an event published outside a transaction is silently dropped: the listener never runs and nothing is logged. An `AFTER_ROLLBACK` or `AFTER_COMPLETION` listener never sets it: for an event published outside a transaction Spring runs such a listener anyway (for `AFTER_ROLLBACK` it only logs a WARN, "fallback execution on AFTER_ROLLBACK phase"), so a compensating `AFTER_ROLLBACK` listener would undo an operation that succeeded.

**SVC-40** — A listener method is named `on{EventName}` (`onOrderCanceled` for `OrderCanceledEvent`), and the field holding the publisher is `applicationEventPublisher`.

---

**SVC-41** — A broker publish from an `AFTER_COMMIT` listener (SVC-36) is lost for good when the process dies or the broker is unavailable between the commit and the send; consumer redelivery (SVC-42) cannot help a message that was never sent. A message whose loss leaves another deployable inconsistent — a state change it must apply (SVC-19) — is written in the same transaction as the change into an outbox table and sent by a relay that retries until the broker acknowledges, or the publisher names the reconciliation job that re-derives and resends it. Any other publish (a notification, a cache hint) is best-effort, and the publishing method's KDoc says so.

## 12. Message consumers

A consumer bean is a `*Listener` ([SVC-34](#10-service-vs-component)) and its handler is idempotent ([SVC-30](#8-writes-duplicates-and-idempotency)).

**SVC-42** — A message whose handling fails is redelivered with a delay up to the consumer's maximum attempts, then published to its dead-letter destination and terminated. One shared helper does this for every consumer with a dead-letter destination: the listener passes its destination and log text, and a per-listener copy of the redelivery logic is duplication to fold into that helper. A consumer that must also undo work when the attempts run out passes its own on-exhausted callback to the same helper. A consumer with nothing to quarantine to discards the message after the last attempt (its backstop being, e.g., a periodic stale-work sweep). A periodic snapshot that the next message supersedes (a node status heartbeat) may be acked and dropped on failure instead.

## 13. Transport DTO suffix

**SVC-43** — A DTO's suffix is decided by one question: **does it travel over the message broker**. Anything published to or consumed from the broker is `*Message`; a Spring event that stays inside one JVM is `*Event`.

**SVC-44** — `*Message` names are verb-first with no tense; a noun or adjective phrase with no verb is left as is. `*Event` names are past participles.

| Suffix | Target | Word order and tense | Example |
|---|---|---|---|
| `*Message` | every DTO carried by the message broker — to external systems and between the project's own services | **verb-first**, no tense (a noun phrase is left as is) | `ShipOrderMessage` · `CancelOrderMessage` · `CreateNotificationsMessage` · `PaymentResultMessage` |
| `*Event` | in-process Spring `ApplicationEvent` only — never serialized onto the broker | **past participle** | `OrderCanceledEvent` · `MemberCreatedEvent` · `PaymentCompletedEvent` |

An argument object of a direct method call that itself converts it into the `*Message` it publishes (a `*Record` handed to a recorder) is neither an event nor sent over the broker, so it takes neither suffix.

A broker DTO is often a **command or request** (`CancelOrder`, `ShipOrder`, `RequestRefund`, `CreateNotifications`), not an event — it takes `*Message` regardless.

**Do not copy an external system's inverted names.** `OrderCancelPacket`-style noun-verb names are someone else's wire idiom; action DTOs here are verb-first without exception (`ActivateMemberCommand`, `ShipOrderCommand`, `CancelOrderCommand`). A noun or adjective phrase has nothing to invert, so leave it alone (`PaymentResultMessage`, `StockStatusMessage`, `OrderReadyMessage`).

For the same operation, the service input and the wire **share the verb-object and differ only in suffix**: `CancelOrderCommand` ↔ `CancelOrderMessage` · `ShipOrderCommand` ↔ `ShipOrderMessage`.

**Not in scope** — having `Message` or `Event` in the name is irrelevant:

| Not one of these | Owning rule |
|---|---|
| `ChatMessage` (JPA entity) · `EmailMessage` (value object) | domain nouns, not transport DTOs |
| `*Request` / `*Response` | [CTL-5](controller.md#4-request-and-response-dtos) · [CTL-6](controller.md#4-request-and-response-dtos) |
| `*Command` | [service §3](#3-command-and-result) |
| `*Listener` / `*Publisher` / `*Mapper` | [SVC-34](#10-service-vs-component) |

**The topic or subject is not the class suffix**: an `event`/`command` segment in a topic name is the **traffic direction** axis (a fact another system reported, a command this system issues), while the suffix says **which transport contract layer** the DTO belongs to. An `….event.payment-result` topic carrying a `PaymentResultMessage` is not a contradiction, and topics are not renamed to match suffixes.

✅ `CancelOrderMessage` (to an external system) · `OrderCanceledEvent` (in-process) · `CreateNotificationsMessage` (between own services) — ❌ `OrderCancelEvent` (inverted and not an event) · `FileUploadedEvent` (rides the broker yet `Event`)

## 14. ErrorCode numbering

`ErrorCode` is an **interface** in the shared module, and each service module holds its own implementing enum at the same path (e.g. `{module}/.../util/exception/ErrorCode.kt`). The shared module holds one concrete enum, `CommonErrorCode` (`UNEXPECTED` · `MISSING_REQUIRED_FIELD` · `INVALID_PARAMETER` · …), raised by the shared `GlobalExceptionHandler`.

**Prefixes.** Each domain has its own prefix (`ErrorCode.ORDER_NOT_FOUND` → `"ORDER-1000"`); the common prefix covers the module's shared HTTP infrastructure. Several enums can draw from the common prefix (each module's `ErrorCode` plus any shared-module enums), so check all of them before allocating a common number.

**SVC-45** — A new code is the highest number of its prefix + 1. A removed number is never reused, and the remaining codes are never renumbered to close the gap — a code keeps one meaning in logs and metrics across deployments.

**Collisions across services are allowed.** The same code number in two service modules may carry different meanings; the service context separates them. Do not align numbers across services, and do not report a collision as a defect. There is exactly one deciding question: *must one client respond differently to the same `type`?* If not, the collision is harmless.

**SVC-46** — When one concept appears in several services (`MISSING_REQUIRED_FIELD`, …), each service registers its own code, unless the shared `GlobalExceptionHandler` already raises it from `CommonErrorCode`. Number alignment is a bonus, not a requirement.
