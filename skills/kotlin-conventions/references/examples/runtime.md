# Runtime examples

## KTR-6 — Logger base class

```kotlin
// ✅ Good — extend the Logger base class, log through lambda-form calls
class OrderService : Logger() {
    fun ship(id: UUID) {
        logger.info { "Order shipped: id=$id" }
    }
}

// ❌ Bad — never use LoggerFactory
private val log = LoggerFactory.getLogger(javaClass)
```
