---
name: check-conventions
argument-hint: "[all] [strict|select]"
description: "Use when the user wants code audited against the convention skills that apply to it AND fixed — the code-versus-convention axis, for every language and framework that has a *-conventions skill installed, each on its own files. It edits code: rule-decided violations are fixed directly, judgment items are asked — or, in strict mode, applied as the rules lean. Triggers on \"convention audit\", \"check conventions\", \"fix rule violations\", \"duplicate code review\", \"common method extraction review\", or a request to scan a branch or the whole codebase for convention violations. NOT for tests that are missing or badly written (use check-tests), NOT for docs-versus-code drift (use sync-docs), and NOT for a read-only review."
---

# Convention Check — Code ↔ Convention Drift Detection & Fix

Scan code against the convention skills that apply to it, report violations, fix the rule-decided ones and ask about the rest. This skill is an engine: it holds no rule and names no language. Everything specific — which files, which rules, which lint, which build command, which extra checks — comes from the `## Contract` of each convention skill in scope ([the Contract](../common-conventions/SKILL.md#the-contract-of-a-convention-skill)) and from the **conventions audit** file that Contract names.

**Apply policy**: does NOT stop at reporting — **directly FIXES every `fix` finding** (the rule decides the change), **handles every `ask` finding by the [apply mode](#apply-mode--strict-or-select)** — `select` asks the user about them together and applies the answers, `strict` applies the change a rule leans toward without asking — then in Phase 5 **updates docs when a fix is doc-visible**.

Rules are cited by identifier (`PREFIX-N`). The prefix names the reference file that owns the rule; that file's `## 1. Hard Rules` table lists its rules.

## Method

- **Output language**: write the report in the user's language; headings stay in English.
- **Dispatch**: scan and verification agents are read-only `Explore` subagents, fix units are `general-purpose`; each kind goes out in waves of at most 20 agents, one wave per message. If a subagent lacks a tool, instruct a Bash `find`/`grep` fallback (use `grep -F` or bracketed classes for patterns containing a paren).
- **Partitions are derived from the filesystem on every run** — never from a remembered list.
- **Model roles (pinned)** — coding-workflow's [Scan → verify → fix](../coding-workflow/SKILL.md#scan--verify--fix): scan `model: sonnet` (Phase 2) → verify `model: opus` (Phase 2.5) → fix `model: sonnet` (Phase 4). A scan record is a candidate, never applied as it stands; the verifier re-judges every record and owns the final `old → new`; a fix unit applies only verified records. A scan that does not hold up is re-run with `model: opus` ([Re-scan triggers](#re-scan-triggers)) and verified the same way. Everything else about tiers and retries follows [coding-workflow](../coding-workflow/SKILL.md#parallel-dispatch--model-tiering).

## Convention skills in scope — each file by its own stack

Read the `## Contract` of every `*-conventions` skill installed beside this one. A skill is **in scope** when its *Applies when* condition holds in the repository. A skill and everything it *builds on* form a **stack**; a stack contained in another is not run on its own. Each file belongs to the stack whose *In-scope files* command lists it, and is audited by the *Code rules* of every skill of that stack.

Every later phase runs once per stack, on that stack's files only: a partition never mixes stacks, and a rule of one stack is never reported on another's code. A repository where no skill applies gets no audit: STOP and say which conditions were checked.

Test files are audited here by the code rules that reach them. The *Test rules* — how a test is written and which tests must exist — are the `check-tests` skill.

## Scope — two modes (set by the user's request)

- **Default (no argument) — current-branch changes (committed OR modified)**: the files each stack's *In-scope files* command lists — committed since the base ∪ working tree ∪ untracked; the command owns the exact union and the base-branch detection. Each in-scope file is audited **end to end** (full content, not just changed lines). If the set is empty in every stack, STOP and tell the user there is nothing to audit, suggesting the `all` mode — do NOT silently widen to a full audit.
- **`all` — the ENTIRE codebase**: the same command with its all flag, for every stack.
- **Both modes** leave out build output and generated sources. Both modes always run end to end — detect, report AND fix — and always run the extra passes of the conventions audits. The ONLY difference between the modes is **which files are in scope**.

## Apply mode — strict or select

Set right after Phase 0 finds a non-empty in-scope set. The scope mode picks the files; the apply mode picks what happens to the `ask` records — the findings where the existing code needs a design choice; each conventions audit lists its kinds under "Judgment queue". Take it from the request — `strict` / `엄격`, `select` / `선택`, combinable with the scope (`all strict`). When the request names neither, ask one `AskUserQuestion` before Phase 1 with these two options:

| Mode | `ask` record with a `(Recommended)` option (a rule leans toward it) | `ask` record no rule decides |
|---|---|---|
| **`strict`** — conform the existing code to the conventions | applied as that option, no question | left as is, reported "left as is — no rule decides" |
| **`select`** — compare with the existing code and apply item by item | asked (Phase 4 § Ask) | asked |

`strict` asks the user nothing else. `fix` records, the scripts, the verification and Phase 5 are the same in both modes.

## Tooling & parallelism

- Discover files → **Glob**. Search patterns → **Grep**. Read contents → **Read**.
- **Lint is a script, never an agent's eye.** Each skill's *Lint* field gives a report command, a fix command where one exists, and its exit codes. The orchestrator runs the report command once during Phase 2 on the stack's in-scope files; its hits are findings of the rules it names, and no agent re-reports them. After the fixes it runs the fix command on the same file list — never the whole tree in default mode — then the report command again on the edited files: **a clean exit is the self-verification** for those rules. An exit code the Contract describes as "nothing scanned" or "tool missing" is reported, never read as clean.
- **Agent report schema** — every finding is one record: `file:line · rule (ID, or the label the conventions audit gives the check) · action (fix|ask) · old → new (or delete)`. `fix` = the cited rule decides the change and the agent gives the exact `old → new`; `ask` = a judgment-queue kind, or a finding with no exact `old → new`. Tell each agent to quote the **current text of the line** in `old` so the verifier and the fix unit can check the line; a record whose `old` does not match the file is dropped, not guessed. Do not repeat an item already reported earlier in the session.
- **Verified record** (Phase 2.5 output) — `file:line · rule · verdict (fix|ask|drop) · old → new (final) · reason (one line, for ask and drop)`. Only `fix` verdicts reach a fix unit; `ask` verdicts carry the question and its concrete options for the judgment queue, the proposed change first and marked `(Recommended)` when a rule leans toward it — the apply mode reads that mark.
- Scan and verification agents are read-only — they detect, judge and report; they do NOT apply fixes. The Phase 4 fix is applied by `model: sonnet` fix units; the orchestrator runs the scripts, the changes a conventions audit assigns to it and the build and test verification.

**Scope partitioning** (unless the small-scope shortcut applies) — both modes batch the Phase 0 file list into partitions of at most about 300 KB of source (about 85K tokens; measure with `wc -c`), keeping each directory of related code (its production and test files together when they fit) in one partition. Partitions run in waves of at most 20 agents. Pass each agent its **explicit file list**, not a directory glob. A partition holds one stack's files only. Each partition agent runs every check of its stack on its files — no per-check-group split. The union of all partitions MUST cover exactly the in-scope set.

**Prevention first**: a convention skill lists the rules an agent breaks most often, and `coding-workflow` has every coding task check them. A finding here means that step was skipped — fix it, and when the same rule recurs across runs, tighten that list in the skills' source repository (or add an edit-time hook that runs the lint) rather than relying on this audit.

## Small-scope shortcut (default mode only)

When the Phase 0 set is **≤ 5 files in one build unit**, skip the Explore fan-out and the model roles: the orchestrator reads each file end to end, runs Phase 2 and Phase 3 itself and applies the fixes (the scripts and the Phase 1 rule brief still apply). Any larger set uses the batching above. The small path does not relax coverage — the Summary still shows inspected / in-scope.

## Phase 0 — Determine the in-scope file set

Resolve the scope mode from the request BEFORE anything else, then run each stack's *In-scope files* command — with its all flag in `all` mode.

- The command detects the real base branch (never a hardcoded `main` — this branch may fork from `develop`). Report the detected base in the final output (e.g. "base: develop") so the user can sanity-check it.
- Default mode with every list empty → STOP, report "There are no changes to audit on the current branch (base: <detected>)" and suggest the `all` mode. Do NOT widen to a full audit.

Record the in-scope file counts per stack (production and test separately) now — Phase 4 coverage verification checks against them.

## Phase 1 — Collect the rule surface (dynamic)

Do NOT hardcode the check list. On every run, for each stack in scope, read:

- the `## 1. Hard Rules` table of every *Code rules* file of every skill of the stack — a file the Contract conditions on certain files only when those files are in scope;
- the stack's conventions audit files: their checks, their judgment-queue kinds, their extra passes, and the detail sections their "Detail sections to load" table names for the files in scope — nothing else of a reference is loaded;
- the conditions a framework skill puts on the rules of the skill it builds on;
- the project's own rule documents (`CLAUDE.md` / `AGENTS.md` and the docs they route to), which override an installed skill.

Write each stack's result once to its own **rule brief** file — the rule rows, the loaded detail sections, the checks, and the project's overrides — and pass its path to every scan and verification agent of that stack, so no agent re-derives it.

When rules are added or changed, Phase 1 picks them up automatically — Phase 2's checks derive from Phase 1's result.

## Phase 2 — Rule scan (parallel)

Dispatch **one `model: sonnet` agent per scope partition** (Explore, in waves). Each partition agent receives its stack's rule brief and runs on its files: every check the conventions audits list, and every Hard Rules row the lint does not cover — `fix` when the rule's detail section decides the exact change, `ask` when the change needs a design choice the rule leaves open. A check a conventions audit assigns to the orchestrator or to the lint run is not given to an agent, and one it limits to `all` mode runs only there.

Do NOT re-derive the rule bodies in the report — cite the identifier and let the reference own the text.

When a conventions audit has an extra pass that needs an inventory from the scan, each partition agent collects it in the same run.

### Partition completeness — verify, never skip silently

After the parallel agents return, **verify every partition produced a valid structured report** (its `fix` / `ask` records and file inventory). A partition whose agent returned an empty report, an error, a "cannot audit / tool unavailable" message, or no file inventory is a **failed partition** — it did NOT cover its files. For every failed partition, **re-dispatch it with `model: opus`** (as `Explore`; instruct the Bash `find`/`grep` fallback if needed) before proceeding to Phase 4. The audit MUST NOT report results while any partition is unaccounted for — silent partial coverage is the failure mode this guards against.

### Re-scan triggers

Each trigger re-runs the scan with `model: opus` (`Explore`), and its records go through Phase 2.5 like any other:

| Trigger | Re-scan |
|---|---|
| A failed partition (above) | the partition |
| The partition's inspected-file list misses files it was given | the missing files |
| Phase 2.5 drops more than 30% of a partition's records — a scan that misreads the rules misses violations too | the partition |

A partition that still fails after the Opus re-scan is scanned by the orchestrator itself. Report every trigger that fired in the Summary.


## Phase 2.5 — Verification (`model: opus`)

Every scan record passes one verifier before anything is applied. Dispatch one `model: opus` read-only `Explore` agent per partition — or per several small partitions, up to about 200 records — in waves; each receives its records, its stack's rule brief and the detail sections the records cite. For each record the verifier re-reads the cited code with enough surrounding context to judge the rule, then returns a verified record:

- `fix` — the rule decides the change; the final `old → new`, corrected when the proposal was wrong or incomplete.
- `ask` — the change needs a design choice; the question and its concrete options, for the judgment queue, the option a rule leans toward marked `(Recommended)` — none marked when no rule decides between them.
- `drop` — not a violation, `old` does not match the file, or the project's own rule document allows it; one-line reason.

It adds nothing the scan did not report — a miss is the re-scan's job. The orchestrator keeps each partition's fix / ask / drop counts for the drop-rate trigger.

## Phase 3 — Extra passes (ALWAYS run, cannot be skipped)

Every section a conventions audit heads "Extra pass — …" runs on every audit, over that stack's files, exactly as the section describes: its own agents, its own list of what is never a candidate, its own placement rules. Its candidates are a semantic judgment:

- in `select`, every candidate goes to the Phase 4 judgment queue and is applied only when the user approves it;
- in `strict`, a `model: opus` verifier, dispatched as in Phase 2.5, re-judges every candidate against the pass's own tests; each one it keeps is applied as the `(Recommended)` option, each one it drops is reported as left as is.

A stack whose conventions audits hold no extra pass skips this phase, and the report says so.

## Phase 4 — Report & fix

### Coverage verification (before reporting)
Before writing the report, confirm the union of all partitions' inspected-file lists equals the **Phase 0 in-scope set**, per stack. If any in-scope file is unaccounted for, scan it before reporting. The audit's value depends on full coverage of the in-scope set — a partial run is an invalid run.

### Report
- Group findings by check. Each item: `file:line`, the violated rule ID, the rationale (why it is a violation), and the recommended fix.
- Put the candidates of each extra pass in their own section, in the shape the pass defines.
- End with a summary table — including an **inspected-files / total-files** row (production and test) proving full coverage.

### Fix (always — every run)
- Apply every verified `fix` record as its verified `old → new` text. Dispatch one `model: sonnet` `general-purpose` fix unit per partition, in waves; each re-reads the target line, applies the record when `old` matches and returns it unapplied when it does not — it never re-judges or invents a change. Records on a file outside every partition's ownership — a file shared across partitions — are applied by the orchestrator, their single owner, together with the lint's fix command and the changes a conventions audit assigns to it. This always happens — there is no report-only mode. The cited rule decides each change, not taste. A change no rule backs is never invented — that finding is `ask`.
- **Judgment queue (`ask`)** — never applied as a `fix`; the apply mode decides it (next section): every kind the conventions audits list under "Judgment queue", every extra-pass candidate, and any finding with no rule-backed change.
- After fixing, verify **only the build units whose files were edited**, with each skill's *Build and test* commands and its lint report command on the edited files (clean exit). A test that fails because production behaves differently from the rule is reported, not "fixed" by weakening its assertion. A record a fix unit returned unapplied is reported, not retried by guessing.

### Ask (judgment queue)
After the rule-decided fixes are applied and verified, handle the queue by the apply mode:

- **`select`** — ask the user about every queued item **together** with `AskUserQuestion` — up to 4 questions per call, as many calls as the queue needs. Each question names `file:line`, the rule, what the code does now, and concrete options: the proposed change first (marked `(Recommended)` when a rule leans that way) and "leave as is". Apply each answer as given; an item without an answer is left untouched.
- **`strict`** — apply each item's `(Recommended)` option as if the user had chosen it, without a question; an item with no `(Recommended)` option is left untouched.

Then re-run the verification above on the touched build units, and report each item, the answer or the applied `(Recommended)` option, and what changed.

## Phase 5 — Documentation sync (final step, every run)

The audit changes **code**. Those changes can make the project's markdown docs stale.

- **Gate**: update docs only when a fix changed something a doc can cite — a type or file name or location, a public signature, an enum value, a configuration key or default, an error code, an API default, or a convention rule. Comment-only edits, private helper inlining and local-variable folding cannot drift a doc: run the project's docs check if it has one, and write `docs sync skipped — no doc-visible change` in the report.
- When the gate is open, run the `sync-docs` skill in **scoped mode**, passing the list of changed names: it greps the project's docs (`README`, `AGENTS.md` / `CLAUDE.md`, `docs/`) for those names only and reconciles them with the modified code, without editing code or restructuring unrelated docs.
- If this run surfaced a convention *rule* to add or change (not just applied existing ones), write it in the **project's own rule document** under a project-local identifier and report it. Never edit an installed skill: the next install overwrites it, and a reused identifier collides with the skill's. A change to a skill itself is made in the skills' source repository and reinstalled.

## Output Format

```
## Convention Check Result — entire project

### Fixed (N)
**1. {check} — {title}**
- Location: `file:line`
- Rule: {ID}
- Why: {why it is a violation}
- Change: {applied old → new}

### Judgment items (N)
**1. {title}** — `file:line` · rule · question · answer (`select`) or `(Recommended)` option (`strict`) · applied change (or "left as is", with "no rule decides" in `strict`)

### {Extra pass name} candidates (N)
**1. {title}** — locations · the pass's classification · proposal · answer (or `strict` · applied change, or "left as is")

### Summary
| Category | Count |
|----------|-------|
| Fixed | N |
| Judgment items / applied | N / N |
| Extra-pass candidates / applied | N / N, or "no extra pass" |
| Scan records verified (fix / ask / drop) | N / N / N |
| Re-scans with Opus (trigger: partitions or files) | N |
| Lint (report command · exit after fix) | per skill |
| Convention skills in scope | {names, by stack} |
| Scope mode | default (base: <detected branch>) / all |
| Apply mode | strict / select |
| Inspected files / in-scope (production · test) | per stack N / N · N / N (coverage confirmed) |

### Phase 5 — Documentation sync result
{summary of docs modified, or "no drift"}
```

## Self-check

Before reporting, confirm:
- Every partition returned a valid structured report; failed/empty partitions were re-dispatched — none silently skipped.
- Coverage verified: inspected-files count == Phase 0 in-scope count for production and test of every stack; the Summary table shows it.
- Each stack in scope was audited by its own skills: a partition held one stack and got that stack's rule brief, and no rule of one stack was reported on another's code.
- Every extra pass of the conventions audits in scope was performed.
- Phase 5: docs were reconciled when a doc-visible change was made, otherwise the skip was stated.
- Scan agents ran as `Explore` with `model: sonnet`, partitions of about 300 KB of source with related directories kept whole, in waves of at most 20 — or the small-scope shortcut applied and stated.
- Every re-scan trigger was checked, and each triggered re-scan ran with `model: opus` and was verified.
- Every scan record passed a `model: opus` verifier; fix units ran with `model: sonnet`; lint hits came from the lint run, not an agent.
- Every verified `fix` record was applied or reported unapplied.
- The apply mode came from the request or from one question after Phase 0. In `select`, every `ask` finding was asked with `AskUserQuestion` and only the answered ones were applied; in `strict`, every `(Recommended)` option was applied, the rest left as is and reported, and nothing else was asked.
- The files, rules, checks, lint and build commands came from the Contracts and conventions audits read in this run (no hardcoding).
- Phase 0 resolved the scope mode; default-mode empty set stopped instead of widening.
