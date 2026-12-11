# Kotlin conventions audit

**Owns:** What `check-conventions` and `check-tests` need to audit Kotlin code beyond the rule text: which detail sections to load, how each check reports, and which findings need a design choice. **Read when:** One of those commands runs with Kotlin files in scope.

The rules themselves are the Hard Rules tables of `style.md`, `design.md`, `runtime.md` and `testing.md`; this file never restates them.

## Detail sections to load

| Section | Load when the in-scope set contains |
|---|---|
| `style.md` §5 (with the §5.3 decision table) | a main `.kt` file — the comment check. Test files need only KTT-1 |
| `design.md` §2, §4 and §6 | a main `.kt` file — single-use intermediates, method shape, abstractions |

## Checks

A scan agent runs each check on the files of its partition unless the check says otherwise.

- **Comment policy** (KTS-11, KTS-12, KTS-13): apply [style §5](style.md#5-comments-and-kdoc). Its §5.3 decision table owns every test and fix, and its "never commented" list (§5.1) is never a finding — this check does not restate either. Report each finding under the table row it matched — **B1** missing class/function summary · **B2** code-translating · **B3** line comment on simple logic · **B4** history or rationale · **B5** oversized summary — **all `fix`**. A `// ponytail:` comment in the KTS-13 form is never a B3/B4 finding. Each agent reports the exact replacement (`old → new`, or `delete`); for B1, one record per declaration with the proposed KDoc line, never a per-file count. The verifier confirms or corrects the text; the fix unit applies the verified text.
  - **Test files** apply KTT-1 instead: every comment other than `// given` / `// when` / `// then` and tool directives is `delete`; B1 never applies to tests.
- **File organization** (KTS-10): no agent — take the KTS-10 hits of the `kotlin-lint.sh` run, which skips the types [style §4](style.md#4-files) says share a file. Each hit is a `fix`: the orchestrator moves every extra type into its own file in the same package.
- **Every other Hard Rules row** — `kotlin-lint.sh` covers the greppable subset; its rule inventory and each rule's blind spots live in the script's header comment, the single source of truth. Every other row is agent-judged: `fix` when the rule's detail section decides the exact change (a `ZonedDateTime` timestamp field → `Instant`, a duration constant → `Duration`, a no-argument `now()` → the injected `Clock`), `ask` when the change needs a design choice the rule leaves open. Rules that need care:
  - **KTS-6** — a single-expression trailing-lambda call whose `{` · body · `}` are needlessly split across 3 lines: message lambdas (`requireNotNull`/`require`/`check`) always; other single-expression trailing lambdas when the merged line is ≤ 120 characters (a call whose argument itself spans several lines stays as it is).
  - **KTD-8 standard-library first** reports as `fix` a loop, util, or extension function that re-implements or re-wraps a standard-library function; fix = call the standard-library function.
  - **KTD-3–KTD-6 method shape** (design §4, applied in both modes): a one- or two-line delegating private method → `fix` (fold it into the caller); any other limit → `ask`, naming the concrete restructure.
  - **KTD-9** reports as `fix` an abstract base class, type parameter, strategy or factory, configuration flag, or optional parameter with one real use that none of the shapes [design §6](design.md#6-abstractions) keeps covers; fix = fold it into its one use. A one-implementation interface is `ask`: a partition cannot see who else depends on it, and a framework skill may keep the shape.

## Judgment queue

These findings are `ask`, never `fix`: a one-implementation interface (KTD-9) · a rename of a public class or file · a method-shape restructure other than folding a delegating private method (KTD-3 – KTD-6) · any finding with no rule-backed change.

## Tests — for `check-tests`

- Every `KTT` row is judged on the test sources like a code rule: `fix` with `old → new`.
- Test files apply KTT-1 to comments: every comment other than `// given` / `// when` / `// then` and tool directives is `delete`.
- Which tests must exist is decided by the framework skill built on this one; without one, a public function whose behavior no test exercises is a missing-test record, its cases chosen by TD-1.
