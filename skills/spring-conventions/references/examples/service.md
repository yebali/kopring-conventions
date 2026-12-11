# Service examples

## SVC-9 — Validation method naming

```kotlin
private fun checkNotCanceled(order: Order) { if (order.status == Order.Status.CANCELED) throw OrderAlreadyCanceledException(order.id) }
fun verifyResetToken(token: UUID): VerifyResetTokenResult = VerifyResetTokenResult(isValid = repo.findByIdOrNull(token) != null)
fun canCancel(memberId: UUID, orderId: UUID): Boolean = ...
// ❌ validate* prefix forbidden
private fun validateNotCanceled(order: Order) { ... }
```

## SVC-10 · SVC-11 — Structural checks and every missing id

Canonical "reject unknown ids" idiom — collect **all** missing ids, then throw the domain's named exception:

```kotlin
// ✅ structural check stays in the Command, through requireValid (SVC-17)
data class CreateOrderCommand(val productIds: List<UUID>) {
    init { requireValid(productIds.isNotEmpty()) { "productIds must not be empty" } }
}
// ✅ business check is a private Service check* (in ProductService — its own domain's exception, SVC-16)
private fun checkProductsExist(ids: List<UUID>) {
    val missing = ids - productRepository.findAllById(ids).map { it.id }.toSet()
    if (missing.isNotEmpty()) throw ProductNotFoundException(missing)
}
// ❌ throws on the first miss — the client learns one bad id per round trip
ids.firstOrNull { it !in found }?.let { throw ProductNotFoundException(it) }
```

## SVC-16 · SVC-17 — Exception declaration

```kotlin
// ✅ named domain subclass + domain ErrorCode
class OrderNotFoundException(orderId: UUID, cause: Throwable? = null) : EntityNotFoundException(
    errorCode = ErrorCode.ORDER_NOT_FOUND,
    message = "Order not found: orderId=$orderId",
    cause = cause,
)
// ✅ ErrorCode entries are domain-prefixed
ORDER_NOT_FOUND("ORDER-1000", HttpStatus.NOT_FOUND.value(), "Order not found"),
ORDER_ALREADY_CANCELED("ORDER-1001", HttpStatus.CONFLICT.value(), "Order is already canceled"),

// ✅ a Command's structural check — the shared function, one shared code
requireValid(quantity > 0) { "quantity must be positive" }

// ❌ SVC-17
throw IllegalArgumentException("invalid id")
throw BusinessException(CommonErrorCode.UNEXPECTED, "...")
require(quantity > 0) { "quantity must be positive" }   // stdlib require — IllegalArgumentException is not a client error
// ❌ generic code shared across domains (hypothetical entry — the number is a placeholder)
ENTITY_NOT_FOUND("COMMON-XXXX", HttpStatus.NOT_FOUND.value(), "Entity not found"),
```

## SVC-2 · SVC-21 — Cross-domain entity-returning method

Domain B exposes an entity-returning method, and domain A calls it instead of injecting B's Repository directly.

```kotlin
// ✅ the member domain exposes the entity-returning method for cross-domain use
@Service
@Transactional
class MemberService(private val memberRepository: MemberRepository) : Logger() {
    @Transactional(readOnly = true)
    fun getEntity(id: UUID): Member =
        memberRepository.findByIdOrNull(id)?.takeUnless { it.isDeleted } ?: throw MemberNotFoundException(id)   // findById is not filtered (PER-35)
}
// ✅ the order domain asks it instead of injecting MemberRepository, and stores only the id (PER-21)
@Service
@Transactional
class OrderService(private val memberService: MemberService, private val orderRepository: OrderRepository) {
    fun createOrder(command: CreateOrderCommand): OrderResult =
        orderRepository.save(Order(memberId = memberService.getEntity(command.memberId).id)).let(OrderResult::from)
}
```

## SVC-24 — Breaking a bean cycle without `@Lazy`

```kotlin
// ❌ Bad — @Lazy hides the cycle
class OrderService(@param:Lazy private val paymentService: PaymentService) { ... }
class PaymentService(private val orderService: OrderService) { ... }

// ✅ Good — technique (2): move the read-time decoration up to the controller
class OrderController(private val orderService: OrderService, private val paymentService: PaymentService) {
    fun getOrder(orderId: UUID, authUser: AuthUser): OrderResponse =
        OrderResponse.from(
            result = orderService.getOrder(GetOrderCommand(orderId = orderId, memberId = authUser.id)),   // knows nothing about payments
            payments = paymentService.listPayments(ListPaymentsCommand(orderId = orderId)),             // composed in the response
        )
}
class OrderService(private val orderRepository: OrderRepository, ...) { ... }   // no paymentService edge
```

## SVC-27 — Two-stage saveAll

Two-stage `saveAll` when the batch has an FK dependency:

```kotlin
// ❌ loop save — the batch reads as per-row work; JDBC batching comes from hibernate.jdbc.batch_size, order_inserts and non-IDENTITY ids, not from saveAll
command.orders.forEach { row ->
    val order = orderRepository.save(newOrder(row))
    orderItemRepository.save(OrderItem(order, ...))
}
// ✅ parent saveAll, then child saveAll
val orders = orderRepository.saveAll(command.orders.map { newOrder(it) })
orderItemRepository.saveAll(command.orders.zip(orders) { row, order -> OrderItem(order = order, ...) })
```

## SVC-31 · SVC-32 — EnumMapper

```kotlin
// Packet — shared module packet/type/ (protocol adapter only; carries the external wire code)
enum class OrderStatus(val code: Int) { PLACED(1001), CANCELLED(1002) ; @JsonValue val value = code }
// Message — shared module message/type/ (name-serialized, message broker)
// Service — {module}/.../enumerate/
enum class OrderStatus { PLACED, CANCELED }
// Entity — nested in the @Entity class
@Entity
class Order {
    @Enumerated(EnumType.STRING) val status: Status
    enum class Status { PLACED, CANCELED }
}

object OrderEnumMapper {
    fun ServiceOrderStatus.toEntityOrderStatus(): Order.Status = when (this) {   // no `else` — drift becomes a compile error
        ServiceOrderStatus.PLACED -> Order.Status.PLACED
        ServiceOrderStatus.CANCELED -> Order.Status.CANCELED
    }
}
```

## SVC-34 · SVC-35 — Service vs Component

```kotlin
// ✅ a domain use case is a *Service — class-level @Transactional, readOnly on reads (TX-1)
@Service
@Transactional
class OrderService(private val orderRepository: OrderRepository) : Logger() {
    @Transactional(readOnly = true) fun getEntity(orderId: UUID): Order = ...
}
// ✅ a flow with an outbound call is a *Facade — no @Transactional, no Repository (TX-6)
@Component
class OrderFacade(private val orderService: OrderService, private val paymentClient: PaymentClient) { ... }
// ✅ drop "Template" → "AdvisoryLock" names the lock, not the bean acquiring it, so the suffix stays
@Component
class AdvisoryLockTemplate(private val entityManager: EntityManager) { fun acquireLocks(exclusiveKeys: List<String>, sharedKeys: List<String> = emptyList()) { ... } }
// ✅ drop nothing — the bare noun already names the bean
@Component
class InvoiceGenerator(...) { fun generate(command: GenerateInvoiceCommand): GenerateInvoiceResult { ... } }
// ❌ naming an infrastructure wrapper *Service confuses it with a domain service
@Service class AdvisoryLockService(...)
```

## SVC-19 · SVC-20 · SVC-36 · SVC-37 — Cross-domain communication

The deployable `app-service` holds the `user`, `group`, `board` and `notification` domains; `account-service` is another deployable. Creating a group needs the owner's answer (SVC-20 row 2 → inject), creates the group's default board in the same transaction (row 3 → synchronous listener) and notifies the owner after commit (row 3 → `AFTER_COMMIT` listener).

```kotlin
// group/event/GroupCreatedEvent.kt — owned by the publishing domain, named as a past fact
data class GroupCreatedEvent(val groupId: UUID, val ownerId: UUID, val name: String)

// group/service/GroupService.kt — injects UserService for an answer; knows nothing about board or notification
@Service
@Transactional
class GroupService(
    private val userService: UserService,
    private val groupRepository: GroupRepository,
    private val applicationEventPublisher: ApplicationEventPublisher,
) {
    fun createGroup(command: CreateGroupCommand): CreateGroupResult {
        val group = groupRepository.save(command.toEntity(ownerId = userService.getActiveEntity(command.ownerId).id))
        applicationEventPublisher.publishEvent(GroupCreatedEvent(groupId = group.id, ownerId = command.ownerId, name = group.name))

        return CreateGroupResult.from(group)
    }
}

// board/event/BoardEventListener.kt — the board must commit with the group → synchronous
@Component
class BoardEventListener(private val boardService: BoardService) {
    @EventListener
    fun onGroupCreated(event: GroupCreatedEvent) {
        boardService.createDefaultBoard(CreateDefaultBoardCommand(groupId = event.groupId))
    }
}

// notification/event/NotificationEventListener.kt — a lost notification can be resent → after commit, in its own transaction
@Component
class NotificationEventListener(
    private val notificationService: NotificationService,
    private val transactionRunner: TransactionRunner,
) {
    @TransactionalEventListener(phase = TransactionPhase.AFTER_COMMIT, fallbackExecution = true)
    fun onGroupCreated(event: GroupCreatedEvent) {
        transactionRunner.inNewTx {
            notificationService.notifyGroupCreated(NotifyGroupCreatedCommand(userId = event.ownerId, groupName = event.name))
        }
    }
}
```

```kotlin
// ❌ GroupService injects BoardService and NotificationService and ignores what they return — telling, not asking
fun createGroup(command: CreateGroupCommand): CreateGroupResult {
    val group = groupRepository.save(command.toEntity(ownerId = userService.getActiveEntity(command.ownerId).id))
    boardService.createDefaultBoard(CreateDefaultBoardCommand(groupId = group.id))
    notificationService.notifyGroupCreated(NotifyGroupCreatedCommand(userId = command.ownerId, groupName = group.name))   // also runs before commit

    return CreateGroupResult.from(group)
}
```

Between deployables (SVC-19):

```kotlin
// ✅ the caller waits on a read — app-service needs the account to go on, so it reads account-service through its HTTP client
@FeignClient(name = "account-service", configuration = [AccountFeignConfig::class])
interface AccountClient {
    @GetMapping("/api/v1/accounts/{accountId}")
    fun getAccount(@PathVariable accountId: UUID): AccountResponse

    // ✅ the caller waits on a write — the end user receives the copied file, so the call is HTTP
    @PostMapping("/api/v1/files/copies")
    fun copyFile(@RequestBody request: CopyFileRequest): CopyFileResponse
}

// ✅ the caller does not wait — account-service tells app-service to hand over a deleted user's groups; user/kafka/DeactivateUserMessageListener.kt consumes it
@Component
class DeactivateUserMessageListener(private val userService: UserService) {
    @KafkaListener(topics = ["\${app.kafka.topics.deactivate-user}"])
    fun onDeactivateUser(message: DeactivateUserMessage) {
        userService.deactivateUser(DeactivateUserCommand.from(message))
    }
}

// ❌ the same hand-over over HTTP, with the result discarded — it fails when app-service is down and leaves the two sides inconsistent
interface UserClient {
    @PostMapping("/api/v1/users/{userId}/deactivation")
    fun deactivateUser(@PathVariable userId: UUID)
}
```
