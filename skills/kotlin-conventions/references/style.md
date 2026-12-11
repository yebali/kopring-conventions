# Kotlin Style

**Owns:** Kotlin syntax, imports, file organization, comments and KDoc, and DTO naming. **Read when:** Editing any `*.kt` file.

## 1. Hard Rules

| ID | ⚠ | Rule | Detail |
|---|---|---|---|
| KTS-1 |  | Always `import`; never inline a fully qualified name | [§2](#2-baseline) |
| KTS-2 |  | Expression body for simple functions | [§2](#2-baseline) |
| KTS-3 |  | No section banner comments such as `// === Create ===` | [§2](#2-baseline) |
| KTS-4 |  | No `!!`; `requireNotNull` for an internal invariant, `lateinit`/`by lazy` for platform-guaranteed values | [§3](#3-kotlin-syntax) |
| KTS-5 |  | No `@Suppress("UNCHECKED_CAST")`; express the cast type-safely | [§3](#3-kotlin-syntax) |
| KTS-6 |  | A single-expression trailing lambda stays on one line (message lambdas always, others up to 120 characters) | [§3](#3-kotlin-syntax) |
| KTS-7 |  | One blank line before the final `return` of a block body | [§3](#3-kotlin-syntax) |
| KTS-8 |  | In a call with 2+ arguments, name same-typed arguments and every `Boolean`, `null` or literal; other arguments may stay positional | [§3](#3-kotlin-syntax) |
| KTS-9 |  | A `when` over an enum or a sealed type has no `else` branch | [§3](#3-kotlin-syntax) |
| KTS-10 |  | One top-level type per file; types that form one unit (a sealed hierarchy, a util object with its helper enum) share one | [§4](#4-files) |
| KTS-11 |  | Every public top-level type and public function carries a one-line KDoc summary without tags; a private one only when a trigger of the decision table holds | [§5](#5-comments-and-kdoc) |
| KTS-12 |  | Comments and KDoc state current behavior only; line comments only on genuinely complex logic, in Korean domain vocabulary — no past decisions, change reasons, history or future plans | [§5](#5-comments-and-kdoc) |
| KTS-13 |  | A current operational limit may carry one Korean `// ponytail:` comment stating that limit only | [§5](#5-comments-and-kdoc) |
| KTS-14 |  | No filler suffix (`Dto`, `Data`, `Info`, …) on DTO names; when two names collide in one scope and a rename import cannot separate them, the suffix is `Dto` in that casing | [§6](#6-filler-suffixes-and-dto-casing) |

## 2. Baseline

`ktlintFormat` formats and `ktlintCheck` verifies.

**KTS-1** — Always `import`; never inline a fully qualified name (`com.example.…`) in code or tests

**KTS-2** — Expression body for simple functions

**KTS-3** — No banner comments such as `// === Create ===`; the order of the members carries the structure, not a comment

## 3. Kotlin syntax

**KTS-4** — No not-null assertion `!!`, in production code or tests. Unwrap with `requireNotNull(x) { "<context message>" }` when a null at that point is a broken internal invariant; when it is an input the caller can get wrong, throw the named exception the caller branches on. The stdlib `require`/`check`/`error` are not a way around this rule. Where the platform guarantees non-null, express it with `lateinit` or `by lazy` so nullability never arises: a value built on first use (`val logger by lazy { … }` of the KTR-6 base class), or a field a framework fills before use.

✅ `requireNotNull(member) { "member not loaded: id=$id" }` — ❌ `member!!.name`. [Example](examples/style.md#kts-4--not-null-assertion)

**KTS-5** — No `@Suppress("UNCHECKED_CAST")` in any `.kt` file — production, test or helper. Express the cast type-safely (`filterIsInstance<T>()`, a Jackson `TypeReference`, `mapNotNull`) and the suppression becomes unnecessary.

✅ `list.filterIsInstance<Order>()` · `readValue(s, object : TypeReference<Map<String, Any>>() {})` — ❌ `@Suppress("UNCHECKED_CAST") … as List<Order>`. [Example](examples/style.md#kts-5--unchecked-cast)

**KTS-6** — A single-expression trailing lambda stays on one line. The short message lambda of `requireValid`/`require`/`check`/`requireNotNull` always goes on one line with its receiver and arguments; this assumes the project disables ktlint's line-length check (`.editorconfig`: `ktlint_standard_max-line-length = disabled` or `max_line_length = off`; left unset, ktlint 1.x's default `ktlint_official` style caps lines at 140), so length is never a reason to wrap it. Any other single-expression trailing lambda (`let`, `map`, `runCatching`, …) goes on one line when the merged line, indentation included, is at most 120 characters; beyond that it stays on three lines. The 120-character cap limits merging — it does not require splitting an existing one-line lambda that is already longer. Exception for both: when the argument (receiver expression) is itself multi-line, leave it — the wrap comes from the argument, not the lambda.

✅ `requireNotNull(x) { "msg" }` — ❌ splitting `{` body `}` across three lines. [Example](examples/style.md#kts-6--single-expression-trailing-lambda)

**KTS-7** — In a block-body function whose body ends with a top-level `return` preceded by at least one statement, separate that `return` from the line above with one blank line. Not applicable: an expression body (no `return`; prefer it for single-expression functions anyway, KTS-2), a `return` that is the block's only or first statement (never a blank line right after `{`), and mid-function guard or early returns. ktlint cannot enforce it.

✅ `publish(event)⏎⏎ return OrderResult.from(order)` — ❌ `publish(event)⏎ return OrderResult.from(order)`. [Example](examples/style.md#kts-7--blank-line-before-the-final-return)

**KTS-8** — In a call with two or more arguments, name the arguments whose position alone does not say which is which: two or more arguments of the same type (`transfer(from = a, to = b)`), and every `Boolean`, `null` or bare literal (`saveProduct(category, stock = 10, active = true)`). Once one argument of a call is named, every argument after it is named too. Other arguments may be named or positional; a DTO built field by field reads best named. A single-argument call is never named (`findById(id)`, `take(10)`). Naming does not apply to:

- operator and infix calls (`a + b`, `a to b`) — named syntax is impossible;
- Java (non-Kotlin) function calls (`passwordEncoder.matches(raw, encoded)`) — the compiler rejects named arguments there;
- trailing lambdas (`list.map { }`) — the lambda stays trailing;
- Kotlin comparison and math functions (`maxOf`, `minOf`, `min`, `max`) — the arguments are symmetric, so there is no order to mix up;
- the vararg elements of a call (`lockPaths(a, b)`);
- fluent builder chains (`.eq()`, `.and()`, `.where()`).

ktlint cannot enforce it.

✅ `order.assign(memberId = memberId, warehouseId = warehouseId)` · `createMember(profile, active = true)` — ❌ `order.assign(memberId, warehouseId)` (two `UUID`s) · `createMember(profile, true)`. [Example](examples/style.md#kts-8--named-arguments)

**KTS-9** — A `when` whose subject is an enum or a sealed type lists every case and has no `else` branch, as an expression or as a statement. Adding a constant is then a compile error at every place that must decide about it; with an `else` the new constant silently takes the fallback. Cases that share a branch are listed together (`PAID, SHIPPED -> …`). An `else` stays where the subject is open: a `String`, a number, a non-sealed class.

✅ `when (status) { PENDING -> …; PAID, SHIPPED -> …; CANCELED -> … }` — ❌ `when (status) { PENDING -> …; else -> … }`

## 4. Files

**KTS-10** — One top-level type per file (`class`, `object`, `interface`, `enum class`; nested and inner types do not count). Types that form one unit share a file:

- a `sealed class` or `sealed interface` with its direct subtypes (one hierarchy, one file);
- a type with the small type a framework binds to it by annotation, when that framework's convention skill lists the pair.
- a cohesive util file: one `object` with its own extension functions and a helper `enum`;

✅ `sealed interface R { data class A : R; data class B : R }` in one file — ❌ unrelated `class Foo` and `class Bar` in one file.

## 5. Comments and KDoc

**Current behavior only.** Every source comment and KDoc states what the code does now: its observable behavior, contract, preconditions, ordering or current operational limits. Never record past design decisions, reasons for a change, earlier behavior or names, rejected alternatives, ticket or migration history, or future improvement plans. This applies to exception KDoc and `// ponytail:` comments too. Keep decisions in the project's decision records and change history in commit messages.

Explanation is split by altitude — what a reader needs before opening a file differs from what they need mid-body:

| What | Where | Why |
|---|---|---|
| What a public class, interface or object is for | a one-line KDoc (`/** … */`) directly above the declaration (KTS-11) | a reader scanning the package needs it before opening the body |
| What a public function is for, and what its signature does not show | a one-line KDoc above the function (KTS-11) | the caller reads it instead of the body |
| A private declaration's role, when a trigger holds | a one-line KDoc above it (KTS-11) | skip it when the name and types predict the body |
| A genuinely complex line or block | a `//` at that line (KTS-12) | only where a careful reader could still misread the logic after reading it once |
| A current operational limit | one `// ponytail:` line (KTS-13) | the reader needs the current ceiling before relying on the code |
| Past decisions, rationale, change history and future plans | decision records (e.g. `docs/decisions/`) · commit-message body · issue tracker | these do not describe the code's current behavior |

**KTS-11** — Every public top-level type (class, interface, object, enum) and every public function in production code carries a KDoc summary: one line, rarely two, saying what the declaration is for in domain vocabulary — not how it is implemented and not why it exists — and adding at least one fact the name does not carry: what it returns, whom it serves, what it rejects (`/** 주문을 조회한다. */` on `getOrder` adds nothing; `/** 호출자 소유가 아닌 주문은 없는 것으로 답한다. */` does). A function's summary also states what the signature does not show: a side effect its name does not say, an absorbed failure or a return value with a special meaning, an ordering guarantee callers rely on, a precondition, transaction or lock it expects. No `@param`/`@return`/`@throws` tags; the signature already says those. Not covered: an `override` (the supertype's summary applies), a property or constructor parameter, a nested type (the enclosing type's summary covers it), and `src/test/**` ([KTT-1](testing.md#2-test-structure)). A private or internal declaration gets a summary only when a trigger in the decision table ([§5.3](#53-deciding-a-comment-finding)) holds. A summary that keeps growing past ~3 lines to state *what* is a sign the declaration needs splitting, not a longer comment. The snippets in these reference documents leave the summaries out to stay short; production code does not.

**KTS-12** — Line comments are reserved for genuinely complex logic: a branch, calculation, ordering or edge case a careful reader could still get wrong. Most executable lines get none. A self-naming call (`logger.info { }`, `applicationEventPublisher.publishEvent(...)`, a guard clause whose condition names itself), a plain assignment or a one-line CRUD or repository call needs no comment. Tests carry none ([KTT-1](testing.md#2-test-structure)).

- **Present tense, current behavior only.** A comment or KDoc states what the code does now. Do not retain a past decision, a reason for the current design or a change, an earlier behavior or name, a rejected alternative, ticket or migration history, or a future improvement plan. The decision table applies to every comment, including approved exceptions and `// ponytail:` limits. Decisions belong in the project's decision records and history in the commit body.
- **Domain vocabulary, never a translation of the code.** A comment — summary or line comment alike — that renders type and method names back into prose carries no information and drifts on every refactor. Write what it means in domain vocabulary. [Example](examples/style.md#kts-11--kts-12--summaries-and-line-comments)
- **Format.** `//` for line comments, `/** */` for summaries, both written in Korean. Exception messages and log messages (KTR-7) are English. Never copy the same TODO or temporary-policy marker verbatim across files — keep one canonical location.

**KTS-13** — A current operational limit — a global lock, an O(n²) scan, a naive heuristic — may carry one `// ponytail:` line comment: one Korean sentence stating only the current limit. Do not explain why the simplification was chosen or how it might be changed.

```kotlin
// ponytail: 모든 계정의 갱신이 하나의 전역 락에서 직렬 실행된다
```

The marker grants no exception to KTS-12: remove any rationale, history or future plan. Never `#`, never an English sentence, one comment per limit.

### 5.1 What is never commented

**Never commented**: `package` and `import` lines · annotations · property declarations · data-class fields · closing braces · a `logger.info/warn/debug/error { }` line, an `applicationEventPublisher.publishEvent(…)` line, a bare `return X.from(…)` — the message string, the event constructor and the target type already say in domain vocabulary what the line does, so any comment there is translation by construction · `src/test/**` ([KTT-1](testing.md#2-test-structure)).

**A KDoc that marks a deviation is still KDoc.** A declaration the project's rule document lets deviate from a rule names only the current constraint and behavior. Its approval, design rationale and change history belong outside source comments.

### 5.2 ktlint traps

Four ktlint constraints apply to every `//` comment that ends up on a complex-logic line; violating them breaks `./gradlew check`:

| Rule | Constraint |
|---|---|
| `standard:no-multi-spaces` | **Never column-align comments.** Exactly one space between code and `//`. Padding several lines to a common column is a violation on every one of them, and `ktlintFormat` collapses it back |
| `standard:function-literal` · `Expected a newline after '{'` | **Three opener positions reject a trailing comment**: ① a multi-line lambda's `{` or `->` ② an expression-position `try {` or `when (x) {` (the value-assigned form) ③ a `when` branch line. Hoist the comment to its own line above. Statement-position `if (…) {`, `for` and `while` pass |
| `standard:try-catch-finally-spacing` | The opening `{` of `try`, `catch (…)` and `finally` also rejects a trailing comment (`Expected a newline after '{'`). Move the explanation onto the block's first executable line, or above the `try` |
| `standard:blank-line-between-when-conditions` | A trailing comment on a `when` branch makes that condition multi-line and then demands a blank line between every branch. Fine in a `when` whose branches are already blank-line separated; breaks a `when` of packed one-liners — for those, one comment above the `when` |

A multi-line call's `(` is unconstrained (`service.foo( // …` passes), and comments inside a named-argument list are fine (`standard:value-argument-comment` looks at a different position). [Example](examples/style.md#kts-12--comment-ktlint-traps)

### 5.3 Deciding a comment finding

Every comment finding has exactly one fix, so a review never leaves one for a human to judge. For an existing comment or KDoc apply the first of the first five rows that matches; for a missing summary use the last two rows. When two outcomes seem possible for a line comment, delete — a missing comment costs less than a stale one.

| Finding | Test | Fix |
|---|---|---|
| Past decision, rationale, history or future plan | the text records a design choice or change reason, earlier behavior (`기존에는` · `예전에는` · `이전에는` · `바뀌었다` · `옮겼다` · `대체했다`), a rejected alternative, ticket or migration history, or a proposed future change; include exception KDoc and `// ponytail:` comments | delete that clause; keep only a current-behavior fact, or delete the comment when nothing is left. Rewrite a mandatory public summary if no current-behavior fact remains |
| Limit comment | the comment starts with `// ponytail:` and states only a current operational limit | keep it |
| Code-translating | remove every word that is a name in the declaration or on the line, and nothing is left | a line comment or a private summary: delete; a mandatory public summary (KTS-11): rewrite it to state a fact the name does not carry. When a domain fact remains, keep only that fact in domain vocabulary |
| Line comment on simple logic | the line is none of: a non-obvious ordering or boundary, an arithmetic or encoding choice, the domain meaning of a magic value, a transaction or concurrency ordering constraint, a workaround for a library or platform behavior | delete |
| Oversized summary | the summary spends more than ~3 lines on *what* | cut to the one line that says what it is for |
| Missing function summary | the function is public and not an `override`; or it is private and meets at least one trigger: a side effect its name does not say (event, audit row, remote call, file write) · it absorbs a failure instead of throwing, or a return value carries a special meaning (`null` / empty / `false` = X) · callers rely on an ordering or first-wins guarantee · a precondition, transaction or lock expectation is absent from the signature | add one KDoc line in domain vocabulary; when a trigger holds, the line states it. A private function with no trigger gets nothing |
| Missing class summary | the type is public and top-level; or it is private and its name and package do not state its role | add one KDoc line saying what the type is for |

## 6. Filler suffixes and Dto casing

**KTS-14** — Never attach a filler suffix such as `Payload`, `Dto`, `Data`, `Info`, `Object`, `Vo` or `Wrapper` to a DTO or inner class name. The package and the inner class's outer context (`CreateOrderRequest.Item`) already state the role, so the suffix only restates the obvious; leave only the domain meaning on the inner. [Example](examples/style.md#kts-14--no-filler-suffixes)

**The test — strip the suffix and read what is left.** If the remaining noun already points at that type, the suffix is filler.

**When two names collide.** When two or more identically named types must be imported into the same file or scope, first check whether package separation or a Kotlin rename import (`as`) avoids it (e.g. `CreateOrderRequest` imports `CreateOrderCommand.ShippingAddress as CommandShippingAddress`). When neither does, the suffix `Dto` separates them.

**The casing is `Dto`**: lowercase `to` and all-caps `DTO` are forbidden, and mixing them within one scope is forbidden. ✅ `OrderDto` · `ItemDto` / ❌ `OrderDTO` · `ItemDTO`.

