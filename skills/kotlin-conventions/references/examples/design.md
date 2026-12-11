# Design examples

## KTD-1 — Inline single-use intermediates

**(a) Inline the result:**

```kotlin
// ❌ Bad
fun createOrder(request: CreateOrderRequest, authUser: AuthUser): OrderResponse {
    val result = orderService.createOrder(request.toCommand(authUser))
    return OrderResponse.from(result)
}

// ✅ Good — expression body + .let(::from)
fun createOrder(request: CreateOrderRequest, authUser: AuthUser): OrderResponse =
    orderService.createOrder(request.toCommand(authUser))
        .let(OrderResponse::from)
```

**(b) Inline the argument** — with ktlint's line-length check disabled (KTS-6), length is never a reason to extract a `val`; wrap inside the argument instead:

```kotlin
// ❌ Bad — `cmd` exists solely for the uploadProductImages call
val cmd = UploadProductImagesCommand(sessionId = sessionId, files = files)
val saved = imageUploader.uploadProductImages(cmd).files.firstOrNull()
    ?: throw ProductImageNotFoundException(productId)

// ✅ Good — built at the argument position
val saved = imageUploader.uploadProductImages(
    UploadProductImagesCommand(sessionId = sessionId, files = files),
).files.firstOrNull()
    ?: throw ProductImageNotFoundException(productId)
```

**(c) Chain the guards** — fold `if (…) throw` into the chain with stdlib (`ifEmpty {}` / `takeIf {} ?: throw` / `?:`); no custom helper (KTD-8):

```kotlin
// ❌ Bad — an if-throw block breaking the flow (the unfolded form of the line below)
if (path.isEmpty()) {
    throw PathRequiredException()
}
val virtualPath = "${path.trimEnd('/')}/$fileName"

// ✅ Good — the guard folded into the expression with ifEmpty {}
val virtualPath = "${path.ifEmpty { throw PathRequiredException() }.trimEnd('/')}/$fileName"
```

## KTD-2 — No plumbing parameters

```kotlin
// ❌ Bad — memberId is already reachable from the order that is also passed
if (alternativeWarehouseIds.isEmpty()) return keepPending(order = order, memberId = memberId)

private fun keepPending(order: Order, memberId: UUID): OrderReassignedEvent? {
    logger.warn { "Order reassignment skipped: id=${order.id}, memberId=$memberId" }

    return null
}

// ✅ Good — the callee reads it off order itself
if (alternativeWarehouseIds.isEmpty()) return keepPending(order)

private fun keepPending(order: Order): OrderReassignedEvent? {
    logger.warn { "Order reassignment skipped: id=${order.id}, memberId=${order.memberId}" }

    return null
}
```

## KTD-7 · KTD-8 — Latest API and standard library

```kotlin
// ❌ Bad — verbose boilerplate, dated API
val result = ArrayList<String>()
for (member in members) {
    if (member.active) {
        result.add(member.name)
    }
}
return result

// ✅ Good — stdlib, intent visible
return members.filter { it.active }.map { it.name }
```
