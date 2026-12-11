# Kotlin Testing

**Owns:** How a Kotlin test is written whatever it tests: comments, grouping and names, assertions, mocks, temporary files and parameterization. **Read when:** Writing or changing a test.

## 1. Hard Rules

| ID | ⚠ | Rule | Detail |
|---|---|---|---|
| KTT-1 |  | The only comments in a test are `// given`/`// when`/`// then` and tool directives | [§2](#2-test-structure) |
| KTT-2 |  | Group with `@Nested` per feature; `@Nested` class names are English phrases in backticks | [§2](#2-test-structure) |
| KTT-3 |  | Test method names are English sentences in backticks; no `@DisplayName` | [§2](#2-test-structure) |
| KTT-4 |  | AssertJ `assertThat`, never `assert`; enum references, not strings | [§3](#3-assertions) |
| KTT-5 |  | No assertion-free tests and no performance scripts in `src/test` | [§3](#3-assertions) |
| KTT-6 |  | Mocks are strict; only `relaxUnitFun = true` is allowed | [§4](#4-mocks) |
| KTT-7 |  | Temporary files use `@TempDir` | [§5](#5-temporary-files) |
| KTT-8 |  | Group examples with the same setup and assertion in one parameterized test. Generated cases need an independent expectation, bounded work and a replayable failure | [§6](#6-parameterization) |

## 2. Test structure

**KTT-1** — Tests carry no line comments and no KDoc. A test's intent lives in its backtick method name (KTT-3) and its `@Nested` class (KTT-2). The only comments allowed are the `// given` / `// when` / `// then` markers and tool directives such as `// language=json`. The full comment policy is [KTS-12](style.md#5-comments-and-kdoc).

✅ ``fun `rejects an order without items`()`` · ❌ `/** 주문 생성 거부 케이스 */` · ❌ `@DisplayName(...)`

**KTT-2** — Every test class groups its cases with `@Nested`, one inner class per domain feature (order creation, order cancellation, order retrieval). Inner class names are English phrases in backticks (``inner class `order creation` ``), never PascalCase and never Korean.

**KTT-3** — Test method names are English sentences in backticks that state the behaviour: `` `returns the Order when orderId exists` ``, `` `rejects an order without items` ``, `` `canceling an order sets its status to CANCELED` ``. Identifiers inside the sentence (class and field names, enum values, HTTP verbs) keep their spelling. ❌ `shouldReturnOrderWhenOrderIdExists` · `` `주문을 취소하면 상태가 CANCELED 가 된다` ``. `@DisplayName` is not used: the backtick name already is the display name, so `@DisplayName` duplicates it and the two drift. A parameterized case label uses `@ParameterizedTest(name = "...")` (KTT-8).

[Example](examples/testing.md#ktt-2--ktt-3--nested-grouping-and-english-names).

## 3. Assertions

**KTT-4** — Assertions use AssertJ `assertThat(...)`, never Kotlin `assert(...)`. An AssertJ failure shows the actual and expected values where a bare `assert` reports only `Assertion failed`, and one assertion style keeps tests uniform. Use `assertThat(x).isTrue()`, `assertThatCode { … }.doesNotThrowAnyException()` and the like. Assertions compare against enum references, not strings.

**KTT-5** — Every test asserts. A test that only `println`s timings, or runs an early-return guard with no `assertThat`, has no regression signal: give it a real assertion or delete it. A "must not throw" body uses `assertThatCode { … }.doesNotThrowAnyException()` when the behavior is worth pinning. Performance-measurement scripts do not belong in `src/test`, not even as `@Disabled`; run such measurements ad hoc, outside the regression suite.

## 4. Mocks

**KTT-6** — Mocks are strict: `mockk<T>()` and `@MockkBean` without relaxation. `relaxUnitFun = true` is the only relaxation allowed; `relaxed = true` is never used, on a local `mockk()` or a `@MockkBean`. A relaxed mock answers every unstubbed call with a default value, so a call the test did not expect passes silently.

## 5. Temporary files

**KTT-7** — Temporary files and directories come from JUnit `@TempDir`, never from `Files.createTempDirectory` with a manual delete or `deleteOnExit`.

## 6. Parameterization

**KTT-8** — Several concrete cases that exercise the same behavior with the same setup and assertion shape belong in one `@ParameterizedTest`; separate methods there duplicate one verification.

| Shape | Use |
|---|---|
| Every value of an enum (mapper round-trip, per-type behavior) | `@EnumSource` (covers new enum values automatically); exclude special-cased values with `mode = EXCLUDE` |
| Boundary scalars (quantity 0/1/max, page size 0/1/max) | `@ValueSource` |
| (input → expected exception) tables of the checks in a constructor or an `init {}` block | `@CsvSource` (literals) or `@MethodSource` (objects or closures) |
| Type-inference and mapping matrices (cast type, error decoder) | `@CsvSource` |

One table exercises one public rule. Input rows may reach different internal branches while sharing the same assertion. Cases stay explicit, not parameterized, when each has a genuinely different setup or asserts a different invariant; a parameterized body that needs `when(arg)` branches defeats the purpose. Two parameterized tests with the same setup and call merge by adding the second expectation as a column. A path that ignores an input is not parameterized over it: a not-found case repeated for every outcome runs one code path once per value. Readable case labels come from the `@ParameterizedTest(name = "...")` template, not `@DisplayName`; the template carries the input (`name = "{0} → {1}"`), so a failing row names itself.

`@MethodSource` needs a reachable source. Inside a `@Nested` class either (a) annotate that nested class `@TestInstance(TestInstance.Lifecycle.PER_CLASS)` and make the source a member `fun` returning `Stream`/`List`/`Array<Arguments>`, or (b) put the source in a top-level `companion object` with `@JvmStatic` and reference it by fully qualified name (`@MethodSource("com.example.order.OrderControllerTest#cases")`); that name is a JUnit method reference inside an annotation string, so [KTS-1](style.md#2-baseline) does not apply to it. `@EnumSource`, `@ValueSource` and `@CsvSource` need none of this; prefer them.

For generated properties, use the project's existing test tools. Define the input domain, size and trial budget, plus an invariant that would fail for a plausible defect. Generate values that satisfy the preconditions directly. Check that important categories occur and keep rare boundaries as explicit examples. Isolate mutable fixtures per trial. On failure capture the original seed and concrete input, shrink to a small counterexample where supported, and retain the case as a deterministic regression. Incidental random fixture IDs do not exercise a property.
