# Documentation Conventions

**Owns:** The structure of a project's markdown docs — the entry file, topic docs, citations, ownership of a fact — so that an AI agent can find the right section and trust it without re-reading the code. **Read when:** Writing or editing `README`, `AGENTS.md`, `CLAUDE.md` or anything under `docs/`.

An agent reads a doc instead of the code only when the doc is cheaper to load and safe to trust. A doc therefore holds what the code cannot show — a module's responsibility and boundaries, a flow across modules, an invariant, a decision, an operational command, an external contract — and points to the code for the rest.

## 1. Hard Rules

| ID | Rule | Why an agent needs it |
|---|---|---|
| DOC-1 | One short entry file. `AGENTS.md` (or `CLAUDE.md`; when both exist, one holds the content and the other points to it) stays under about 150 lines and holds: what the project is in two lines; the build, test, lint and run commands; a module map (`path` — responsibility, one line each); a routing table *You are touching → Read*; and the project's overrides of a convention skill, keyed by rule ID. Everything else lives in `docs/` | It is loaded into every session, so each line costs context on every task |
| DOC-2 | One topic per doc, in a file named for the topic (`order-cancellation.md`, never `notes.md`). The first line under the title says what the doc covers and when to read it | The agent decides from a file name and one line whether to load it |
| DOC-3 | Every doc is reachable from the entry file's routing table or from a docs index the entry file links | A doc nothing links to is a doc no agent finds |
| DOC-4 | A section stands alone under a heading that names the thing (`## Refund flow`, never `## Overview` or `## Etc`), and never leans on "as described above" | A section is loaded by `grep -n '^## '` plus an offset, without the rest of the file |
| DOC-5 | Code is cited by repository-relative path and symbol in backticks (`internal/order/cancel.go` · `Cancel`), never by line number | A path and a name can be grepped and verified; a line number is stale after one commit |
| DOC-6 | Facts go in tables and lists keyed by an identifier (class, package, configuration key, endpoint, error code); prose is for reasoning. A command is a code block that runs as written from the repository root | A key is greppable, and a row is checked against the code one at a time |
| DOC-7 | A doc does not restate what one source file shows — a signature list, a field-by-field copy of a DTO, an enum's members — and points to the file. A copied list stays when each row adds a fact the code lacks (its meaning, when it applies) | A copy drifts, and the agent then trusts the wrong one |
| DOC-8 | One doc owns each fact, and every other doc links to it. A convention rule is cited by ID (`PREFIX-N`), never copied | Two copies that disagree leave the agent guessing |
| DOC-9 | A doc states the current state only. A decision and its rejected alternatives go to the project's decisions document; history goes to commit messages; plans stay out of reference docs | The agent acts on what it reads as if it were true now |
| DOC-10 | A doc is split when it passes about 600 lines, holds 4 or more unrelated top-level topics, or has a stand-alone H2 over about 250 lines | A doc is loaded whole or by section; an oversized one is skipped or floods the context |

The `sync-docs` skill checks existing docs against these rules and against the code.
