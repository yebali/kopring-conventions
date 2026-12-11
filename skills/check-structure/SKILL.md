---
name: check-structure
argument-hint: "[module]"
description: Use when the user wants to find code that follows every convention yet is still too complex, low-cohesion, or entangled — the code-versus-structural-health axis. Produces a refactoring plan document and never edits code. Triggers on "structural audit", "cohesion audit", "find refactoring targets", "find complex code", "god service", "configuration is tangled", "simplify the structure", or a refactoring-plan request. NOT for convention violations (use check-conventions). Works for every convention skill whose Contract names a structure audit.
---

# Structure Check — code ↔ structural-health Audit (PLAN ONLY)

Find production code that is **hard to work in** — low cohesion, tangled configuration, one-off structures where a general one would do — and hand the result to another model as a refactoring plan document. This skill operates on the **code ↔ structural health** axis.

What counts as a scope unit, how hotspots are ranked, which structures are deliberate and what the checks are come from the **structure audit** of each convention skill in scope: the file its `## Contract` names in the *Structure audit* field ([the Contract](../common-conventions/SKILL.md#the-contract-of-a-convention-skill)). This skill is the engine that runs it.

**Why this is a separate axis, not part of `check-conventions`**: `check-conventions` is rule-bound by construction — it reports what a documented rule forbids. The findings this skill exists for **violate no rule**. A class injecting dozens of dependencies, a setting whose effective value is assembled from four layers, a bespoke mechanism where a plain call fits — every one of those passes a convention audit clean. Nothing else looks for them.

**Apply policy**: **plan only** — **never edits code, configuration, or docs.** The single artifact is one new plan document.

## Method

- **Output language**: write the report and plan in the user's language; headings and identifiers stay in English.
- **Dispatch**: scan-partition agents are read-only `Explore` subagents, all dispatched in one single message. If a subagent lacks a tool, instruct a Bash `find`/`grep` fallback (use `grep -F` or bracketed classes for patterns containing a paren).
- **Partitions are derived from the filesystem on every run** — never from a remembered list.

## Structure audits in scope

Read the `## Contract` of every `*-conventions` skill installed beside this one. A skill is in scope when its *Applies when* condition holds in the repository and its *Structure audit* field names a file. Read that file: it defines the scope unit, the hotspot command, the sources of intentional complexity, the checks, what is never a finding, and notes for ranking. When no skill in scope names a structure audit, STOP and report that no structure audit covers this repository.

## Scope — the request names a unit

The structure audit says what a unit is and how its valid names are read on every run.

- **empty** → the whole repository (every unit's production sources).
- **a unit name** → that unit's production sources only.
- **an unrecognized value** (a typo) → **STOP.** Print the valid unit list and end the run. Do **not** widen to a full scan — silent widening turns a request to look at one unit into an unrequested repo-wide run.

**Two things stay repo-wide even when a unit is named**, because narrowing them would destroy the check itself:
- the **Phase 1 registry** — the rationale docs govern every unit.
- the check for a **generalization opportunity** — it asks "is there already an ordinary pattern for this elsewhere in the repo?". Restricted to one unit, that comparison has nothing to compare against.

Always excluded: build output, generated sources and test sources — the test rules of the convention skill own test structure.

## Tooling & parallelism

- **Hotspot ranking is a script** the structure audit names. Run it in Phase 0 instead of having agents eyeball a directory. Its metric inventory, what each metric leaves out and its blind spots live in the script's header comment; do not re-enumerate them.
- Scan agents are read-only — they detect and report candidates; they never edit and never design fixes. `Explore` (which has no `Edit`) fits exactly.

## Phase 0 — Resolve scope → rank hotspots → derive partitions

1. **Resolve the scope** from the request per the Scope section above. An unrecognized unit stops the run here.
2. **Rank hotspots** with the structure audit's hotspot command, run from the project's repository. The **union of its leaderboards is the hotspot set**. Record it — Phase 3 checks findings against it, and Phase 4 quotes it as evidence.
3. **Derive partitions dynamically** from the filesystem, by the structure audit's partition rule.

Each partition agent receives **its partition's hotspot rows plus its full file list**. The hotspots say where to look first; the file list is what the partition is accountable for.

## Phase 1 — Load the intentional-complexity registry

A project documents its own deliberate oddities. **Skipping this phase produces a report that proposes breaking working design** — and burns the report's credibility with it. Read and build the registry **dynamically** (the docs grow; do not hardcode entries):

- every source the structure audit lists under its sources of intentional complexity;
- the project's own design-decision docs: `CLAUDE.md` / `AGENTS.md`, architecture or decision documents, anything marked "do not revert".

A registry entry is `{structure, why it is deliberate, source citation}`. Phase 3 matches findings against it.

## Phase 2 — Parallel structural scan

Dispatch **one agent per partition** (`Explore`, all in a single message, `model: sonnet`). Each agent runs every check of the structure audit over its partition and returns candidates against a fixed schema. Its brief carries the checks, the audit's "Not findings" list copied whole, and the mechanism-inventory format the audit gives.

**Each agent also returns a mechanism inventory** — one line per non-trivial mechanism it saw, whether or not it became a candidate. Phase 3 cross-references these across partitions. Without it, the generalization check asks a question no partition can answer from inside itself: an agent that sees only its own directory cannot know the repo already has the pattern.

**Required output schema per candidate** (agents produce nothing else — no ranking, no fix design):

```
check: <the check's ID in the structure audit>
file: <path>            (+ method/class name; plans cite methods, not line numbers)
observed: <what is literally there — counts, names, the concrete shape>
why it costs: <what is harder to do because of it>
evidence: <the metric row, grep hit, or quoted lines that back the claim>
```

**Model tiering** (per [coding-workflow](../coding-workflow/SKILL.md#parallel-dispatch--model-tiering)): `model: sonnet` — structural candidates a later gate verifies: the script pins the targets, the checks pin the patterns, and **Phase 3 verifies every surviving candidate against the real code**.

### Partition completeness — verify, never skip silently

After the agents return, confirm **every partition produced a valid structured report**. A partition that errored, returned nothing, or listed no inspected files is a **failed partition** — it did not cover its domain. Re-dispatch each failed partition one tier up (**without `model`**) before proceeding. A zero-candidate report that shows its inspected file list is a valid result, not a failure. Never report while a partition is unaccounted for.

## Phase 3 — Session model: filter, verify, rank

The session model owns this phase; it is not delegated.

1. **Cross-partition consolidation — run this BEFORE filtering.** Merge every partition's mechanism inventory and cross-reference it. A mechanism implemented once per domain is invisible to every partition agent individually and only appears here, so this step produces **new** generalization candidates that then go through the same filtering and verification as the rest. The structure audit lists what to look for.
   > This step is not optional: a duplication spanning two domains that no agent was pointed at (e.g. the same expiring-token store written once in each of two domains) is visible only here.

2. **Filter against the Phase 1 registry.** A candidate matching an entry moves to the **intentional-complexity section** — it is shown with its rationale citation, not deleted, and never enters the work plan. (Suppressing it silently would remove the only chance to notice a rationale has gone stale.)
3. **Deduplicate** — the same cross-domain coupling surfaces from both ends.
4. **Verify every surviving candidate by reading the actual code.** This is the gate that licenses `model: sonnet` in Phase 2. Drop what does not hold up; do not soften a false positive into a weak finding.
5. **Rank** each survivor by:
   - **Scope of change** — trace one plausible follow-up through the affected policy owners. File counts help estimate editing effort.
   - **Regression risk** — does a test cover the affected code today? Untested code ranks riskier, not safer.
   - **Difficulty** — a mechanical rename or move ranks below a change that alters a runtime boundary.
   - the structure audit's ranking notes.

Order the plan **cheapest and safest first**, so the early steps can ship independently of whether the later ones are ever done.

## Phase 4 — Write the refactoring plan document

Write exactly one file: `structure-refactor-<scope>-<YYYY-MM-DD>.md` (`<scope>` = the unit name, or `all`) in the project's plans directory (use the existing convention if there is one, otherwise `plans/`). Per-unit runs must not overwrite each other.

Write it as an execution procedure — one another model executes without needing this conversation.

Required structure:

- **Opening line** — scope actually inspected, the criteria used, and the doc's lifetime (when it is discarded).
- **`P0`..`PN` phases**, cheapest and safest first. Each phase carries: target files and methods · current structure · target structure · change outline · regression tests (which existing tests must stay green, which new one is needed) · **acceptance criteria** (a command to paste and the output to expect).
- **`## Intentional complexity (excluded)`** — every Phase 3 registry match, each with its rationale citation. This section is why a reader can trust the rest.
- **`## Evidence`** — the Phase 0 metric snapshot and the run date, so the next run can tell what moved.

Cite **paths plus method/class names, not `file:line`** — it stays accurate as the file drifts.

## Phase 5 — Inline report

Report in **3–5 lines plus the document path**. Every detail belongs in the document; do not restate it in the terminal. Include the scope, the phase count, the top finding, and how many items landed in the intentional-complexity section.

## Output Format

```
## Structure Audit Result — <scope>

- Inspected: <N> files / <M> partitions (all partitions returned)
- Plan: P0~P<N>, <total> items — top: <one line>
- Excluded as intentional complexity: <N>
- Plan document: `<plans dir>/structure-refactor-<scope>-<date>.md`
```

## Self-check

Before reporting, confirm:
- The checks, the registry sources and the hotspot command came from the structure audit of a convention skill in scope, read this run.
- Phase 0 resolved the scope; an unrecognized unit stopped the run instead of widening.
- Partitions were derived dynamically this run (not a remembered list), by the structure audit's partition rule.
- Phase 2 agents dispatched as `subagent_type: Explore`, all in ONE single message.
- Every partition returned a valid structured report; failed partitions were re-dispatched without `model` — none silently skipped.
- Phase 1 registry was built by reading the rationale docs this run, and Phase 3 actually applied it — the intentional-complexity section exists even if empty.
- Phase 3's cross-partition consolidation ran against the union of every partition's mechanism inventory — not skipped because the per-partition reports already looked full.
- Every finding in the plan was verified against real code by the session model (the gate that licenses `model: sonnet` in Phase 2).
- **No code, configuration, or documentation was edited.** `git status` shows exactly one new file, the plan document.
- The plan is ordered cheapest-and-safest first, and every phase has acceptance criteria that can be pasted and run.
