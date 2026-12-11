# Architecture examples

## ARC-11 — Entity change logging

```kotlin
// ✅ Good — guard → mutate → log only the fields this method assigns, at their current value
fun hold() {
    if (status != OrderStatus.PAID) throw OrderInvalidStatusTransitionException(orderId = id, currentStatus = status, targetStatus = OrderStatus.ON_HOLD)
    status = OrderStatus.ON_HOLD
    logger.info { "Order held: id=$id, status=$status" }
}

// ❌ Bad — separate companion logger, or a vague message with no change detail,
//          or a reflection dump of every field
fun hold() {
    status = OrderStatus.ON_HOLD
    logger.info { "order changed" }
}
```
