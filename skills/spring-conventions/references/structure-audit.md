# Spring structure audit

**Owns:** What `check-structure` needs to find Spring Boot code that follows every rule yet is hard to work in: the scope unit, the hotspot script, the sources of intentional complexity, the five checks and what is never a finding. **Read when:** `check-structure` runs with this skill in scope.

`<spring-conventions>` below means this skill's directory.

## Scope unit — a Gradle module

- Valid module names are read from `settings.gradle.kts` on every run, never from a list written here. `scripts/structure-metrics.sh` performs the same validation and is the executable source of truth for it.
- The audited files are a module's `src/main`. `build/`, generated sources and `*Test.kt` are out: test structure is owned by `testing.md` and `test-coverage.md`.
- Partitions: one per in-scope module, and for a large module one per top-level domain directory under its base package. Keep the domain split when the scope is a single module — it is what preserves the parallelism.

## Hotspot ranking

```bash
bash <spring-conventions>/scripts/structure-metrics.sh --top [module]   # per-metric leaderboards, from the project's repository
```

It prints a leaderboard per metric (`deps` · `xdomain` · `funs` · `depth` · `cfg` · `loc`); the union of those lists is the hotspot set. The metric inventory, what each metric leaves out and its blind spots live in the script's header comment, the single source of truth. `BASE_PACKAGE`, `DOMAIN_SEGMENTS` and `SHARED_RE` tune the `xdomain` metric.

## Sources of intentional complexity

Build the registry from these on every run; an entry is `{structure, why it is deliberate, source citation}`.

- `rationale.md` here and in `kotlin-conventions` — why a rule is this way, including which look-alike duplications a rule mandates.
- The project's own design-decision docs: `CLAUDE.md` / `AGENTS.md`, architecture or decision documents, anything marked "do not revert".
- `architecture.md` §4 (prefer the plain option, ARC-5 — **the upper gate is the exact test check S4 applies**, and its list of hoisted call sites), §2 (module and package layout) and §7 (how the Kotlin rules apply here), with `kotlin-conventions` `design.md` §6 (KTD-9, the shapes that stand with one use).
- `transactions.md` §3 — the "Boundary needed when" table, which separates a justified transaction boundary from a relocatable one.
- The `## 1. Hard Rules` table of every reference — a rule whose conditions name a specific structure.

## Checks

- **S1 — Cohesion.** A class whose methods split into disjoint field-usage clusters (the methods using fields A/B never touch C/D — two classes wearing one name). A service reaching into 3+ other domain packages. A class whose name no longer covers what it does.
- **S2 — Complexity.** Nesting or private-call depth past the limits of [KTD-4/KTD-5](../../kotlin-conventions/references/design.md#4-method-shape), where an early return, a guard, or lifting a step flattens it; a method doing several unrelated things in sequence; branching that a `when` table or a map lookup expresses directly. **A long flat `when` is not a finding** — a flat table is the target shape, not the problem.
- **S3 — Configuration entanglement.** A setting whose effective value is assembled across 2+ layers (`application*.yml` ↔ env var ↔ database setting row ↔ profile ↔ `@ConditionalOn`); a bean graph that differs per profile; one value read in two places with different defaults. Cross-check against the project's own configuration-ownership rule, if it has one, before reporting.
- **S4 — Special-case structure.** A shape that exists for exactly one caller: an interface with one implementation, a dedicated executor / AOP / custom propagation / extra transaction boundary where the plain form fits, a hand-rolled utility that Kotlin stdlib or Spring already ships. Apply the ARC-5 upper gate verbatim: *if the controller makes the external call and passes its answer in the Command, does the Service method stay one plain transaction?* **Never propose moving DB work out of its Service method** — that splits a unit that must commit together; what moves is the external call's location.
  - **Before reporting a one-implementation interface, trace the bean graph.** Dependency inversion is the sanctioned way to break a Spring bean cycle (SVC-24 bans `@Lazy` and requires moving the responsibility instead), so a one-impl interface whose direct-injection alternative would close a cycle is **correct design, not indirection**. Follow the chain the direct injection would create, hop by hop, across the whole module — **not just your partition** — before claiming the interface is redundant. A partition-local view sees "one interface, one impl, one caller" and reaches the wrong verdict.
- **S5 — Generalization opportunity.** N near-identical bespoke implementations that one pattern **already used elsewhere in this repo** would cover. Name the existing pattern and where it already lives; a proposal to invent a new abstraction is not an S5 finding.

## Not findings

The five kinds of intentional sameness listed in [conventions-audit.md](conventions-audit.md#extra-pass--duplication-and-extraction-review) are never reported: each is a convention working as designed. That list is the single source; copy it into every agent's brief. **A long flat `when` is not a finding** either — a flat table is the target shape.

## Mechanism inventory

Each agent also returns a mechanism inventory — one line per non-trivial mechanism it saw (`<name> — <what it does> — <the shape: entity kind, storage, key collaborators>`), whether or not it became a candidate. Phase 3 cross-references these across partitions. Without it, S5 asks a question no partition can answer from inside itself: an agent that sees only its own directory cannot know the repo already has the pattern.

The cross-partition step looks for: the same storage and lifecycle shape under two names, the same policy assembled in two services, a helper re-implemented beside an existing shared one in the shared modules or a module's `util/`.

## Ranking notes

- Regression risk: does a `*Test.kt` cover the affected code today? Untested code ranks riskier, not safer.
- Difficulty: a mechanical rename or move ranks below a change that alters a transaction or concurrency boundary.
- For a proposed extraction, identify what a caller can change independently afterward ([KTD-9](../../kotlin-conventions/references/design.md#6-abstractions)).
