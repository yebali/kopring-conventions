# Testing examples

## KTT-2 · KTT-3 — Nested grouping and English names

```kotlin
// ✅ Good — @Nested per domain feature, English backtick names, no @DisplayName
class OrderServiceTest : SpringBootTestSupport() {
    @Nested
    inner class `order creation` {
        @Test fun `creates the order`() { ... }
        @Test fun `rejects the order when stock is short`() { ... }
    }

    @Nested
    inner class `order cancellation` {
        @Test fun `canceling an order sets its status to CANCELED`() { ... }
    }

    @Nested
    inner class `order retrieval` {
        @Test fun `returns the order`() { ... }
    }
}

// ❌ Bad — PascalCase group, @DisplayName, a Korean name, a camelCase name
class OrderServiceTest : SpringBootTestSupport() {
    @Nested
    inner class Create { ... }

    @DisplayName("Create Order")
    @Test
    fun `주문을 생성한다`() { ... }

    @Test
    fun shouldCancelOrder() { ... }
}
```

## KTT-8 · TD-1 — A case table at a capacity boundary

A caller may claim a positive amount up to and including the remaining capacity. Rejection leaves the remaining amount intact. With three units remaining, the table covers the neighboring values at both cutoffs. A wrong return value and a rejected call that consumes capacity are independently visible.

```kotlin
class CapacityTest {
    @Nested
    inner class `claiming capacity` {
        @ParameterizedTest(name = "{0} units → accepted={1}, remaining={2}")
        @CsvSource("-1, false, 3", "0, false, 3", "1, true, 2", "2, true, 1", "3, true, 0", "4, false, 3")
        fun `only an accepted claim consumes capacity`(amount: Int, accepted: Boolean, remaining: Int) {
            val capacity = Capacity(remaining = 3)

            assertThat(capacity.claim(amount)).isEqualTo(accepted)
            assertThat(capacity.remaining).isEqualTo(remaining)
        }

        @ParameterizedTest(name = "starting with {0} units")
        @ValueSource(ints = [2, 3, 8, 16, 32])
        fun `two positive claims may exhaust capacity`(initial: Int) {
            for (first in 1 until initial) {
                val capacity = Capacity(remaining = initial)

                assertThat(capacity.claim(first)).describedAs("first claim %s of %s", first, initial).isTrue()
                assertThat(capacity.claim(initial - first)).describedAs("claim after %s of %s", first, initial).isTrue()
                assertThat(capacity.remaining).describedAs("remaining after split at %s of %s", first, initial).isZero()
            }
        }
    }
}
```

The exact-fit row detects an exclusive upper bound. Rows outside the range detect a rejection that still changes state. The second test exercises all 56 positive splits across the five starting values. A defect that charges only the first claim can pass every single-call example and fail this property. Each split starts from a fresh instance and a failure reports the split.
