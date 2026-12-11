# Test coverage examples

## COV-4 — Private method via public input

```kotlin
// ✅ Good — reach a private branch via a combination of public inputs (this one test covers the deny branch of the private check)
val order = saveOrder()
orderService.ship(ShipOrderCommand(orderId = order.id))
assertThatThrownBy { orderService.cancel(CancelOrderCommand(orderId = order.id)) }
    .isInstanceOf(OrderNotCancelableException::class.java)

// ❌ Bad — calling private directly via reflection / bypassing by relaxing visibility (both prohibited)
OrderService::class.declaredMembers.first { it.name == "checkCancelable" }.call(...)
internal fun checkCancelable(...) { ... }   // do not change production visibility for the sake of tests
```
