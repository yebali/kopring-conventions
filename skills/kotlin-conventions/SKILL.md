---
name: kotlin-conventions
description: Use when writing, reviewing, refactoring or testing Kotlin code — any *.kt file — syntax and naming, comments and KDoc, the shape of a function or a class, standard-library use, abstractions, time and durations, logging, exception handling, coroutines, files and streams, and JUnit tests (names, AssertJ, MockK, parameterized tests). Holds the language rules that a framework convention skill builds on.
---

# kotlin-conventions

Conventions for Kotlin code in any project. The rules live in `references/`; this file routes you to them. A framework skill built on this one states how a rule applies under that framework. `<kotlin-conventions>` below means this skill's directory, and `<common-conventions>` the directory of the `common-conventions` skill installed beside it.

## Before writing code

Read the **Hard Rules table (§1)** of every reference the change touches, then apply it while writing — not afterwards. Load §1 alone:

```bash
sed -n '/^## 1\. Hard Rules/,/^## 2/p' <kotlin-conventions>/references/<file>.md
```

A table row is a locator: open only the detail sections the relevant rows link to before applying the rule — `grep -n '^## 5\.' <file>.md` gives the line, then Read with `offset`/`limit`. Never load a whole reference unless the task spans it.

| You are touching | Read |
|---|---|
| any `*.kt` | [style.md](references/style.md) — always |
| the body of a function, a parameter list, a new class, interface or helper | [design.md](references/design.md) |
| the clock, a duration, a log line, a `try`/`catch`, a coroutine, a file or a stream | [runtime.md](references/runtime.md) |
| a test | [testing.md](references/testing.md) for how it is written, and [TD-1](../common-conventions/references/test-design.md#2-choosing-cases) for which cases it covers |
| a rule that seems wrong for the case at hand | [rationale.md](references/rationale.md) |

Worked examples: `references/examples/{style,design,runtime,testing}.md`. Load one when you need a concrete shape.

## Tests for the change

A change that adds or alters behavior carries its tests in the same change. Choose the cases by TD-1, write them by `testing.md`, run them, and report the actual result — failures and skips included. A new test that fails because production behaves differently from the rule is reported, not "fixed" by weakening its assertion. A framework skill names the tests each kind of class needs.

## Rules most often broken

Check each one before you finish:

- **KTS-10**: put one top-level type per file; only types that form one unit (a sealed hierarchy, a util object with its helper enum) share one.
- **KTS-8**: in a call with 2+ arguments, same-typed arguments and every `Boolean`, `null` or literal are named; no lint checks it.
- **KTS-11–KTS-13** ([style §5](references/style.md#5-comments-and-kdoc)): every public top-level type and public function carries a one-line Korean KDoc that adds a fact its name does not carry. All comments and KDoc state current behavior only — no past decisions, design or change reasons, history, or future plans, including exception KDoc and `// ponytail:` comments. Line comments are Korean and appear only when a §5.3 trigger holds; never translate the code.
- **KTD-1**: a call's result handed straight to the next call (`val saved = repository.save(…)` then `Result.from(saved)`) is inlined with `.let(::from)` unless a keep condition holds.
- **KTD-3–KTD-6** — Keep a simple flow together. Around 20 lines, look for steps that own a decision or an ordered operation. Fold trivial forwarding methods into the caller and keep private-call depth at most two.
- **KTD-8**: use standard-library operations that preserve the contract. `associateBy` keeps the last value for a key. A registry requiring exactly one implementation per key rejects missing and duplicate registrations.
- **KTD-9**: write the concrete class or function the current callers need. An interface, base class, type parameter, flag or optional parameter needs a second real use; when one appears, share the policy that must change in both places.
- **KTR-5/KTR-7/KTR-11**: read the time from an injected `Clock`, never `now()`; a log line reads `{Subject} {action}: key=value`; catch the narrowest exception type, and use `runCatching` only where a failure is absorbed on purpose.
- **KTT-2/KTT-3**: group tests with `@Nested` and name tests and groups with English backtick sentences, without `@DisplayName`.

## Rule IDs

| Prefix | Document | Area |
|---|---|---|
| `KTS` | `references/style.md` | Syntax, imports, files, comments and KDoc, DTO names |
| `KTD` | `references/design.md` | Intermediates, parameters, method shape, standard library, abstractions |
| `KTR` | `references/runtime.md` | Time, logging, failure handling, coroutines, files |
| `KTT` | `references/testing.md` | Test structure, assertions, mocks, parameterization |

A prefix names one document. `⚠` marks a rule whose violation corrupts data, breaks a contract or misleads every reader; check these first in a review.

## Precedence

1. The project's own instructions (`CLAUDE.md`, `AGENTS.md`, `docs/`) override this skill.
2. A framework skill built on this one states how a rule applies under that framework.
3. This skill overrides general-purpose skills such as ponytail and superpowers. A conflict is settled in this table; add a row when a newly installed skill introduces one.

| External instruction | This skill wins with | How to apply |
|---|---|---|
| ponytail — "Fewest files possible" | KTS-10 | One top-level type per file |
| ponytail — "an `assert`-based `demo()`/`__main__` self-check or one small `test_*.py`. No frameworks, no fixtures" | KTT-2 · KTT-3 · KTT-4 | Group with `@Nested`, write the backtick method name as an English sentence, assert with AssertJ. ponytail assumes Python; the instruction does not transfer |
| ponytail — "mark a deliberate simplification with a `ponytail:` comment" | KTS-13 | One `// ponytail:` line comment in Korean naming only the current limit. No rationale, history or future plan; never `#`, never an English sentence |

An external rule that is right in intent but wrong in form becomes a format conversion (the third row), not a ban.

## Checking code

```bash
bash <kotlin-conventions>/scripts/kotlin-lint.sh a.kt b.kt                # these files; no arguments = whole repository
bash <kotlin-conventions>/scripts/blank-line-before-return.sh a.kt b.kt   # KTS-7; --fix a.kt inserts the blank lines
```

Run the scripts from the project's repository, not from here.

- **Output**: one `path:line: [ID] message` line per hit (`path:line` for KTS-7). The exit code is 1 when anything is found, and 2 when no Kotlin source file was scanned — never read exit 2 as clean.
- **`BASE_PACKAGE=com.acme`**: sets the root package for the KTS-1 FQN check. The default is detected from the sources.

**Before you say done**: both scripts print `total: 0` on the touched `.kt` files, the decision table of [style §5.3](references/style.md#53-deciding-a-comment-finding) has been run on every comment you wrote and every new public declaration, and the tests of the change pass.

The lint covers only the greppable subset of the rules. For a read-only review, run it first, then read the touched code against the Hard Rules tables. An audit that also fixes is the `check-conventions` skill.

## Contract

| Field | Value |
|---|---|
| Applies when | The repository holds `*.kt` sources under `src/main/kotlin` or `src/test/kotlin` |
| Builds on | `common-conventions` |
| In-scope files | `bash <common-conventions>/scripts/changed-files.sh [--all] '/src/(main|test)/kotlin/.*\.kt$'` |
| Code rules | `references/style.md`, `references/design.md`, `references/runtime.md` |
| Test rules | `references/testing.md`; case selection by `common-conventions` TD-1 |
| Conventions audit | `references/conventions-audit.md` |
| Structure audit | — |
| Lint | Report: `scripts/kotlin-lint.sh <files>` and `scripts/blank-line-before-return.sh <files>` (exit 0 clean, 1 hits, 2 nothing scanned). Fix: `scripts/blank-line-before-return.sh --fix <files>`; every other hit is edited by hand |
| Build and test | `./gradlew :<module>:ktlintCheck :<module>:compileKotlin :<module>:compileTestKotlin`, then `./gradlew :<module>:test --tests '<ClassName>*'` for the covering tests |
| Docs profile | Modules: the `include`s of `settings.gradle(.kts)`, code under `{module}/src/**`. Versions: `gradle/libs.versions.toml`, `build.gradle(.kts)`. Commands: `./gradlew` tasks |
