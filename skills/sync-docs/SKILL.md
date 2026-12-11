---
name: sync-docs
argument-hint: "[restructure | write <topic>]"
description: "Use when the user asks to sync, audit, restructure or write a project's markdown docs (README, AGENTS.md / CLAUDE.md, docs/) so that they match the code and an AI agent can find and trust what it needs — the docs-versus-code axis, in a project of any language. Triggers on \"sync docs\", \"docs audit\", \"check docs against code\", \"are the docs up to date\", \"outdated docs\", \"stale docs\", \"docs drift\", \"restructure the docs\", \"make the docs agent-friendly\", \"document this module\"; also invoked by check-conventions Phase 5 (scoped mode) after code fixes. Auto-applies doc fixes and never edits code. NOT for code-versus-convention violations (use check-conventions)."
---

# Sync Docs — docs ↔ code, shaped for an agent reader (AUTO-APPLY)

Reconcile the repository's markdown **docs** with the **code**, and keep them in the shape an AI agent can use: found by a grep, read one section at a time, and trusted without re-reading the code. The doc fixes are **auto-applied** — invocation itself is the approval. This skill **never edits code**.

- **Sibling axis (routing only)**: code ↔ convention → `check-conventions`, which invokes this skill in its Phase 5.

## Method

- **Output language**: write the report in the user's language; headings stay in English. A doc keeps the language it is written in.
- **Dispatch**: one read-only `Explore` subagent per scope, all dispatched in one single message. If a subagent lacks a tool, instruct a Bash `find`/`grep` fallback (use `grep -F` or bracketed classes for patterns containing a paren).
- **Scopes and the docs profile are derived from the filesystem on every run** — never from a remembered list.
- **Model tiers and retries**: [coding-workflow](../coding-workflow/SKILL.md#parallel-dispatch--model-tiering) owns them. Phase 2 scope agents and Phase 2B batch agents return candidates the session merges → `model: sonnet`; edit-applying agents choose wording → inherit.

## Operating principle

- **Code** is the authoritative description of what the system is today. **Docs** are claims about it, and drift when the code changes and they do not. Find every claim the code contradicts, then correct the doc, never the code.
- The shape of a doc is the `DOC` rules of [docs.md](../common-conventions/references/docs.md): what a doc holds, how it is found, how it cites code. Every doc this skill writes or edits follows them, and Phase 2B checks the existing docs against them.
- Document only what exists now. No speculative documentation.

## Docs profile — where the truth lives

Read the `## Contract` of every `*-conventions` skill installed beside this one ([the Contract](../common-conventions/SKILL.md#the-contract-of-a-convention-skill)). For each skill whose *Applies when* condition holds in the repository, its *Docs profile* field says where the modules, the versions and dependencies, the configuration keys, the schema and the commands are read from. A repository several skills apply to takes every profile, each for its own modules. A part of the repository no profile covers is read from its own build manifest, the code that reads configuration, and its task runner.

A convention skill owns the bodies of the rules that carry its prefixes, and its rationale file their reasons. The project's own rule document owns its own rules and its overrides of a skill.

## Modes

- **Default (no argument) — full sync**: Phases 1 → 4 over every scope.
- **Scoped** — the caller passes a list of changed names (class, file, function, enum value, config key, error code, endpoint); `check-conventions` Phase 5 does. Grep every doc scope of Phase 1 for those names only; a doc that mentions none is not read further. Run Phase 2 on the matching docs, with the briefs limited to claims about those names. Skip Phase 2B. Phase 3 applies only the fixes for those claims; Phase 4 reports them and names the names that matched no doc.
- **`restructure`** — a full sync in which the items Phase 2B would only surface (splits, moves, slimming the entry file, removing restated code) are applied too: the request is the approval.
- **`write <topic>`** — write one new doc for code that exists. Read the code first, write the doc by the `DOC` rules, add it to the routing table or index (DOC-3), then run Phase 2 on it alone to verify every claim.

## Phase 1 — Discover documentation scopes

**Enumerate scopes, not individual files.** A *scope* = a directory owning a coherent doc set plus the code those docs describe:

- **Root scope** — the repository root's `README*.md` and `AGENTS.md` / `CLAUDE.md`, plus all `docs/**/*.md`. Verifies against repository-wide code and the docs profile's manifests.
- **Module scopes** — one per directory other than the root that has a `docs/` folder or its own `README.md`. Each owns those docs and verifies against the code, migrations and resources under that directory.

Exclude `.git/**`, `build/**`, `vendor/**`, `node_modules/**`, and agent skill or command directories (`**/skills/**`, `**/commands/**`).

Before dispatch, list each scope's `.md` files and skim their openings to build a claim map (versions, type and package names, tables, enum values, configuration keys, migrations, commands, cross-links).

## Phase 2 — Detect drift (one agent per scope, parallel)

**Dispatch one Explore agent per scope**, all in a single message. #agents = #scopes; don't cap, don't collapse (unless a scope has no docs). Each agent's brief, `{scope}` substituted:

> Audit the `{scope}` documentation against code in `{code-root}`. Doc root: `{docs-root}`. Report only drift — mismatches, contradictions, missing coverage the code makes obvious. Use `file:line`. Don't list things in sync.

Per-agent checklist (whatever applies):
- Referenced files, types, packages and migrations still exist at the stated path.
- Version numbers and image tags match the docs profile's manifests.
- Lists a doc keeps (enum members, error codes, endpoints) are complete and current.
- Tables and columns match the latest migration state.
- Configuration key and environment variable names match the docs profile's configuration source and the code that reads them.
- Every documented command still exists (a build task, a script path) with the stated arguments.
- Cross-references between docs (including cross-scope) resolve.
- Two docs on the same topic don't contradict.
- Any *code* that violates a rule the doc states is surfaced for the user — code fixes are out of scope.

Merge all agents' findings before Phase 2B.

## Phase 2B — Structure check (docs vs. the `DOC` rules)

Phase 2 compares docs ↔ code; 2B compares the docs with the `DOC` rules, with each other and with themselves. The session measures sizes and reachability itself (§1, §2); the rest fans out by batch:

- Split the doc set into batches of ≤ ~200 KB (`wc -c`), keeping a directory's docs together, and dispatch one `Explore` agent per batch in one message.
- Give every agent the `DOC` Hard Rules table and the heading index of the whole set (`grep -nE '^#{1,3} ' <docs>`) so it can check a block against a same-topic section outside its batch.
- Each agent returns its §3 – §5 items; the session merges duplicate clusters that share a block across batches, then picks each cluster's owner.

| § | Check (`DOC` rule) | Finding | Apply policy |
|---|---|---|---|
| 1 | Size (DOC-1, DOC-10) — `wc -l`, `grep -cE '^##? '`, each H2's span | An entry file over ~150 lines; a doc past a DOC-10 limit. Propose target file names, which sections move, the links to redirect, and what the entry file keeps | Surfaced — a split or move is a naming decision. Applied in `restructure` |
| 2 | Reachability and opening (DOC-2, DOC-3) | A doc no routing table or index links; a doc without its one-line "what and when" opening; no entry file at all | Auto: add the routing row or index line and the opening line (🟡). A missing entry file is surfaced with a draft; written in `restructure` |
| 3 | Addressability (DOC-4, DOC-5, DOC-6) | A vague heading; a section that leans on "above"; a line-number citation; a path that is not repository-relative; a command outside a code block | Auto (🟡): cite path and symbol, make the path repository-relative, fence the command. A heading is renamed only together with every link to its anchor |
| 4 | Duplication (DOC-8) — a body block (paragraph, table, list, code) verbatim or >80% similar in 2+ files; headings alone are not duplication | The owner is the doc whose stated purpose matches the topic. A convention rule body is owned by the convention skill whose prefix it carries: cite it by ID. Rule *rationale* belongs in the owner's rationale or the project's decisions document | Auto (🟡): replace each other copy with `> See [<owner>](<relative-path>#<anchor>) for details.`, keeping the surrounding narrative. Diverged copies are reconciled into the owner first, and the report says so |
| 5 | Redundancy and scope (DOC-7, DOC-9) | A paragraph restating an adjacent table or code block; 2+ examples of one rule; a dead anchor; a section copying what one source file shows; history, rationale or plans inside a reference doc | Auto (🟡) for restated paragraphs, extra examples and dead anchors. Removing restated code, and moving history or plans to the decisions document, are surfaced with the pointer text that would replace them; applied in `restructure` |

Merge 2B findings with Phase 2 before Phase 3.

## Phase 3 — Apply every fix (no confirmation gate)

**Do not ask which items to apply.** Every Phase 2 item and every "Auto" item of 2B is applied — invocation is the approval. Surfaced items go to `Items to confirm`, unless the mode is `restructure`.

Classify internally (for ordering, reporting and flagging what cannot be auto-fixed):
- 🔴 **Severe** — the doc describes code that no longer exists, or behavior opposite to the current code. Apply first.
- 🟠 **Missing content** — a module, domain, command or configuration key in the code that a doc owning that topic lacks. Apply next, as a row or a line in that doc (DOC-6, DOC-7), not as a new narrative.
- 🟡 **Stale details and structure** — renamed types, moved files, outdated examples, small factual errors, and the "Auto" items of 2B. Apply.
- ⚪ **Judgment calls** — apply the most-likely-correct interpretation from the code; if truly undecidable, leave it untouched and record it in `Items to confirm`.

Edit rules: every edit and every added line follows the `DOC` rules; otherwise preserve the doc's tone, ordering and heading style; update all docs touched by one change in the same pass. Dispatch **one `general-purpose` agent per scope** in parallel to apply that scope's fixes (root-scope cross-link fixes belong to the root scope's agent), each with the `DOC` Hard Rules table in its prompt. After all moved topics and incoming references are updated, run the repository's docs check script if it has one.

## Phase 4 — Report

```
## Document Sync Result (docs ↔ code)

### Modified files
- **<file path>**: <reason for change> — <summary of the change>

### Items to confirm
- <surfaced structure items with their proposal, ⚪ items that could not be auto-applied, and items that need a code change rather than a doc change>
```

## Non-negotiable rules

- **Never edit code** — if a doc-vs-code mismatch can only be resolved by a code change, surface it and stop.
- Do **not** remove a doc's content outside `restructure`, unless the code it describes is gone or another doc owns a verbatim copy.
- Do **not** add speculative documentation — only what exists right now.
- Versions, configuration keys and commands match the docs profile's authoritative files exactly.
- Never copy a convention rule body into a project doc, and never edit an installed skill.
