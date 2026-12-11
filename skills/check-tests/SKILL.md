---
name: check-tests
argument-hint: "[all] [strict|select]"
description: "Use when the user wants the tests of a codebase audited AND completed — the code-versus-test-rules axis, for every language and framework that has a *-conventions skill installed. It edits test code only: tests that break a test rule are fixed, tests the rules require but that do not exist are written and run, judgment items are asked — or, in strict mode, applied as the rules lean. Triggers on \"check tests\", \"test audit\", \"coverage audit\", \"which tests are missing\", \"write the missing tests\", \"are these tests enough\", or a request to scan a branch or the whole codebase for missing or badly written tests. NOT for writing the tests of a change in progress (the convention skill does that while coding), and NOT for production-code violations (use check-conventions)."
---

# Test Check — Code ↔ Test Rules Drift Detection & Fix

Audit tests against the test rules of the convention skills that apply to them, fix the tests that break a rule, and write and run the tests the rules require but the suite lacks. This skill is an engine: it holds no rule and names no language. The files, the rules, the lint and the build commands come from the `## Contract` of each convention skill in scope ([the Contract](../common-conventions/SKILL.md#the-contract-of-a-convention-skill)).

**Apply policy**: does NOT stop at reporting — fixes every rule-decided finding in a test, **writes every missing test and runs it**, and handles `ask` findings by the apply mode. It **never edits production code**: a new test that fails because production behaves differently from the rule is reported.

## It runs on the check-conventions engine

Everything below is [check-conventions](../check-conventions/SKILL.md), unchanged, with the differences this section lists: the Method and model roles, the stacks of convention skills in scope, the two scope modes (`all` or the branch's changes), the apply mode (`strict` / `select`), partitioning and the small-scope shortcut, the record schemas, partition completeness, the re-scan triggers, the `model: opus` verification, coverage verification, the judgment queue and the self-check.

| check-conventions | Here |
|---|---|
| Rules: the *Code rules* files | The *Test rules* files of every skill of the stack — how a test is written, which tests must exist, and the case-selection rules they cite — plus the section of each conventions audit headed "Tests — for `check-tests`" |
| Files audited | Test files are judged against the rules for how a test is written. Production files in scope are read to decide which tests must exist: each one is compared with the tests that cover it, in or out of the in-scope set |
| Findings | `fix` and `ask` records on test files, and **missing-test records** |
| Extra passes (Phase 3) | None |
| Fix units | Fix units edit test files only. **Test-writing units** write the missing tests |
| Phase 5 docs sync | Skipped — an added or corrected test cannot drift a doc; the report says so |

## Missing-test records

- **Record** — `test file (existing or to create) · rule ID · action fix · target · cases to add (one line each: input → expected)`. The conventions audit says what a target is and names the rules that require the test. The cases come from the case-selection rule the test rules cite; an expected result comes from the contract, a worked example or an independent model, never from running the code.
- **Scan** — each partition agent returns the records of its production files together with its findings on test files.
- **Verify** — the `model: opus` verifier judges each record like any other: it keeps, trims or drops cases — a case that duplicates what an existing test already proves is dropped — and adds nothing the scan did not report.
- **Write** — after the rule fixes, dispatch test-writing units (`general-purpose`, `model: sonnet`) with the verified case lists, split as the conventions audit says, and never finer than one unit per build unit: concurrent agents in one build unit conflict on its shared test helpers. Each unit receives its records and its stack's test rules, and writes the tests and nothing else — no production edits, no commit, no build or test run.
- **Run** — the orchestrator runs each skill's *Build and test* commands on the build units that were edited: the tests written or edited in this run and the tests covering the same classes. A new test that fails because production behaves differently from the rule is reported with its output, not "fixed" by weakening its assertion.

## Output Format

```
## Test Check Result — entire project

### Tests fixed (N)
**1. {title}** — `file:line` · rule {ID} · change: {applied old → new}

### Tests written (N)
**1. {target}** — rule {ID} · `test file` · cases: {list} · result: pass / reported failure

### Judgment items (N)
**1. {title}** — `file:line` · rule · question · answer (`select`) or `(Recommended)` option (`strict`) · applied change (or "left as is")

### Summary
| Category | Count |
|----------|-------|
| Tests fixed | N |
| Tests written / failing | N / N |
| Judgment items / applied | N / N |
| Scan records verified (fix / ask / drop) | N / N / N |
| Re-scans with Opus (trigger: partitions or files) | N |
| Convention skills in scope | {names, by stack} |
| Scope mode | default (base: <detected branch>) / all |
| Apply mode | strict / select |
| Inspected files / in-scope (production · test) | per stack N / N · N / N (coverage confirmed) |
```

## Self-check

Before reporting, confirm the check-conventions self-check, and:
- The rules came from the *Test rules* files and the "Tests — for `check-tests`" sections read in this run.
- Every production file in scope was compared with its tests, and every missing-test record passed the verifier.
- Missing tests were written by units no finer than one per build unit, and the orchestrator ran them.
- No production file was edited; every failing new test is in the report with its output.
