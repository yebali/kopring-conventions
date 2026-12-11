# Transactions examples

## TX-1 · TX-8 — Transactional placement and the boundary API

```kotlin
@Service
@Transactional
class OrderService(...) : Logger() {
    @Transactional(readOnly = true) fun getOrder(command: GetOrderCommand): OrderResult = ...
    fun createOrder(command: CreateOrderCommand): OrderResult = ...                      // the class-level transaction
    @Transactional(rollbackFor = [IOException::class])
    fun importOrders(command: ImportOrdersCommand): ImportOrdersResult = ...             // a checked exception can leave it (TX-2)
}
// ❌ class-level readOnly — a write method that forgets its override loses its writes without an error (TX-3)
@Service @Transactional(readOnly = true) class OrderService(...)
// ❌ no class-level annotation — a method that forgets its own runs every repository call in a separate transaction
@Service class OrderService(...)
// ❌ a Service that calls out — the charge would run inside the transaction (TX-5)
@Service @Transactional class OrderService(private val paymentClient: PaymentClient, ...)
```

Boundary API — a bean that is not a Service opens a boundary through `TransactionRunner`:

```kotlin
// ❌ hand-rolled REQUIRES_NEW with no reason to exist
private val tx = TransactionTemplate(requireNotNull(transactionTemplate.transactionManager) { "..." })
    .apply { propagationBehavior = PROPAGATION_REQUIRES_NEW }
// ❌ readOnly hidden in a field of the raw template, around a pure read (TX-8, TX-9)
private val readTransactionTemplate = transactionTemplate.asReadOnly()
val page = readTransactionTemplate.execute { ... }
// ✅ an AFTER_COMMIT listener's write (TX-10)
transactionRunner.inNewTx { notificationService.notifyGroupCreated(command) }
// ❌ inTx inside a Service or a Facade — the Service method is the boundary (TX-1, TX-6)
```

## TX-6 · TX-7 — Facade and compensation

This example makes one outbound attempt. If the client retries, it may report a definitive rejection to the Facade only when it knows the outcome of the entire operation (TX-7).

```kotlin
// ❌ Bad — the Service calls out: the HTTP call runs inside the transaction and holds the row lock for its whole duration
@Service
@Transactional
class OrderService(private val orderRepository: OrderRepository, private val paymentClient: PaymentClient) {
    fun placeOrder(command: PlaceOrderCommand): PlaceOrderResult {
        val order = orderRepository.save(command.toEntity())   // INSERT (lock held, before commit)
        val payment = paymentClient.charge(order.id)           // HTTP — the payment system can't touch the same row

        return PlaceOrderResult.from(order = order, payment = payment)
    }
}

// ✅ Good — the Facade lists the flow; each Service call commits on its own and the external call runs between them
@Component
class OrderFacade(private val orderService: OrderService, private val paymentClient: PaymentClient) : Logger() {
    fun placeOrder(command: PlaceOrderCommand): PlaceOrderResult {
        val order = orderService.createOrder(command.toCreateOrderCommand())      // commits as PAYMENT_PENDING, lock released
        val payment = try {
            paymentClient.charge(orderId = order.id, idempotencyKey = order.id)   // outside any transaction; the key stops a retry or reconciliation from charging twice
        } catch (e: PaymentDeclinedException) {              // the receiver definitively rejected the operation
            safeDeleteOrder(orderId = order.id, memberId = command.memberId)      // explicit compensation
            throw e
        }                                                    // a timeout, reset or 5xx is an unknown outcome: it propagates, and the order stays PAYMENT_PENDING for reconciliation

        return orderService.completePayment(CompletePaymentCommand(orderId = order.id, paymentId = payment.id))
            .let { PlaceOrderResult.from(order = it, payment = payment) }
    }

    private fun safeDeleteOrder(orderId: UUID, memberId: UUID) {
        runCatching { orderService.deleteOrder(DeleteOrderCommand(orderId = orderId, memberId = memberId)) }
            .onFailure { e -> logger.warn(e) { "Failed to compensate: orderId=$orderId" } }
    }
}
```

## TX-11 · TX-12 — Lock selection: advisory vs Redis

*If the project uses PostgreSQL advisory locks / Redis.*

```kotlin
// ✅ startup seeding in an initializer bean (not a Service) — mutual exclusion is needed all the way to the commit, so inTx wraps only the lock and the DB work (TX-12)
@EventListener(ApplicationReadyEvent::class)
fun init() {
    transactionRunner.inTx {
        advisoryLockTemplate.acquireLocks(exclusiveKeys = listOf(LOCK_KEY))
        seedCategories()
    }
}
// ✅ periodic work — if it is not acquired, the next cycle recovers
distributedLockTemplate.runIfAcquired(key = LOCK_KEY, ttl = LOCK_TTL) { staleOrderService.cancelStaleOrders() }
// ❌ advisory outside a transaction — the lock is released at once and blocks nothing (no error, no log)
@EventListener(ApplicationReadyEvent::class)
fun init() { advisoryLockTemplate.acquireLocks(exclusiveKeys = listOf(LOCK_KEY)); seedCategories() }
// ❌ a fallback that waits and then runs unlocked — it reads as if the "lock" guaranteed something it does not
fun runAwaitingLock(key: String, ...) {
    while (...) { if (runIfAcquired(...)) return }
    logger.warn { "Lock wait timed out, running unguarded" }
    block()
}
```

Narrow the boundary to lock + DB work only:

```kotlin
// ❌ work that must happen after the commit is dragged inside the transaction — and @Transactional sits on a bean that is not a Service (TX-1)
@EventListener(ApplicationReadyEvent::class)
@Transactional
fun initialize() {
    advisoryLockTemplate.acquireLocks(exclusiveKeys = listOf(LOCK_KEY))
    ensureDefaultCategories()
    catalogSyncExecutor.execute { syncCatalog() }   // starts in the uncommitted state
}
// ✅ boundary covers only the lock + the DB work — acquireLocks sits inside the transaction inTx opens, so the advisory requirement still holds
@EventListener(ApplicationReadyEvent::class)
fun initialize() {
    transactionRunner.inTx {
        advisoryLockTemplate.acquireLocks(exclusiveKeys = listOf(LOCK_KEY))
        ensureDefaultCategories()
    }
    catalogSyncExecutor.execute { syncCatalog() }   // after the commit
}
```

## TX-13 — Lock-key helper

*If the project uses PostgreSQL advisory locks.*

Key-building rule lives in one private helper; call sites name only the target:

```kotlin
// ✅ the rule lives in one place; the call site passes only the target
private fun lockCategoryPaths(vararg paths: String) = lockCategoryPaths(paths.toList())
private fun lockCategoryPaths(paths: List<String>) {
    advisoryLockTemplate.acquireLocks(
        exclusiveKeys = paths.distinct(),
        sharedKeys = paths.flatMap { it.strictAncestorPaths() }.distinct(),
    )
}
lockCategoryPaths(command.path)
lockCategoryPaths(command.sourcePath, command.targetPath)

// ❌ the same rule spelled differently at every call site — omitting distinct() causes nothing to happen
acquireLocks(
    exclusiveKeys = listOf(command.sourcePath, command.targetPath).distinct(),
    sharedKeys = (command.sourcePath.strictAncestorPaths() + command.targetPath.strictAncestorPaths()).distinct(),
)
```
