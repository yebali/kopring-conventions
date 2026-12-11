# yebali-coding-skills

Coding conventions as agent skills, in three layers: rules common to every language, rules of a language, and rules of a framework built on that language. Every rule carries an identifier (`PER-19`, `KTS-4`, `GO-4`, …) so a review, a commit message or a project document can cite it.

This file describes the skills: what each one is, how they depend on each other, and how to install and run them. How the repository is laid out and how to change a skill is in [AGENTS.md](AGENTS.md).

## Skill structure

There are three kinds of skill. Every installed skill is also a slash command under its own name.

| Kind | Skills | Named |
|---|---|---|
| Convention skills — hold the rules, applied while code is written | `common-conventions`, `kotlin-conventions`, `spring-conventions`, `go-conventions`, `coding-workflow` | for what they cover |
| Audit commands — check a codebase against the convention skills, on request | `check-conventions`, `check-tests`, `check-structure`, `sync-docs` | verb first |
| Branch commands — start and maintain the branch a change is made on | `start-dev-issue`, `start-qa-issue`, `start-hotfix-issue`, `rebase` | verb first |

```
spring-conventions ──► kotlin-conventions ──► common-conventions ◄── go-conventions
                                                      ▲
      coding-workflow · check-conventions · check-tests · check-structure · sync-docs
      (reach a language or framework skill only through its Contract table)

start-qa-issue · start-hotfix-issue ──► start-dev-issue        rebase (stands alone)
```

### Convention skills

Convention skills hold rules and are named for what they cover. They apply while code is written.

| Skill | Layer | Use it to |
|---|---|---|
| `common-conventions` | common | Write project docs an AI agent can search and trust (`DOC`) and choose the cases a test needs (`TD`). Holds `scripts/changed-files.sh`, which lists a branch's changed files. |
| `kotlin-conventions` | language | Write, review, refactor or test Kotlin code: syntax and naming, comments, the shape of functions and classes, time, logging, failure handling, coroutines, and JUnit tests. Holds `scripts/kotlin-lint.sh`. |
| `spring-conventions` | framework, on `kotlin-conventions` | Write, review, refactor or test Kotlin Spring Boot code: controllers, clients, services, transactions, JPA/QueryDSL persistence, configuration, and the tests each kind of class needs. Holds `scripts/spring-lint.sh`. |
| `go-conventions` | language | Write, review or test Go code. Its rules build on the community-standard `cxuu/golang-skills`. Holds `scripts/go-lint.sh`. |
| `coding-workflow` | common | Set the baseline for any coding task: apply the convention skills that cover the code while writing, write the tests the change needs, run the lint and tests before saying done, plan and review parallel subagent work. |

### Audit commands

They hold no rule and name no language: each reads the Contract of the convention skills that apply to the repository.

| Command | It does |
|---|---|
| `/check-conventions [all] [strict\|select]` | Audits code against its convention skills, fixes the violations a rule decides, and asks about the rest — or, in `strict`, applies what the rules lean toward. It edits code. |
| `/check-tests [all] [strict\|select]` | Audits tests against the test rules, fixes them, and writes and runs the tests the rules require but the suite lacks. It edits test code only. |
| `/check-structure [module]` | Finds code that follows every rule yet is too complex or tangled, and writes a refactoring plan. It never edits code. |
| `/sync-docs [restructure \| write <topic>]` | Finds where the markdown docs no longer match the code and fixes the docs by the `DOC` rules. It never edits code. |

Without `all`, a command works on the files changed on the current branch. Every installed skill is also a slash command under its own name.

### Branch commands

They have no link to the convention skills.

| Command | It does |
|---|---|
| `/start-dev-issue <issue>` | Creates a `platform-backend` worktree and branch from `origin/develop` for a PLTF Jira issue, and drafts the implementation plan as an HTML page. |
| `/start-qa-issue <issue>` | Starts an issue found during QA on a `bugfix/` branch from `origin/release`, with the same HTML plan page. |
| `/start-hotfix-issue <issue>` | Picks or creates the `hotfix/v<version>` branch and starts the fix on a `bugfix/` branch from it, with the same HTML plan page. |
| `/rebase [<branch>]` | Fetches and rebases with `--autostash`. A conflict is put to the user as a choice, never resolved; it then checks for duplicate migration numbers and compiles. Works in any repository. |

The plan steps and the `plan.html` template live once, in `start-dev-issue`; the other `start-*` commands follow them with their own base and PR target. The `start-*` commands are written for the PLTF Jira project and the `platform-backend` repository. The plan page of `/start-dev-issue` takes its comment widget from the `draft-designs` skill of `yebali-work-skills` when that skill is installed beside it, and is written without the widget otherwise.

## Install

The skills install with the [`skills`](https://skills.sh/) CLI through `npx`; nothing else is needed.

```bash
npx skills add yebali/yebali-coding-skills -g -y            # the latest version, every skill, for the user
npx skills add 'yebali/yebali-coding-skills#v1.0.0' -g -y   # one version, by its tag
npx skills add yebali/yebali-coding-skills -l               # list the skills without installing
```

- `-g` installs for the user (`~/.agents/skills/`), so every project sees the skills. Without it they land in the current project (`.agents/skills/`).
- Agents that read `~/.agents/skills/` (Codex, Cursor and others) use them as installed; Claude Code gets a link under `~/.claude/skills/`. `-a <agent>` picks the agents.
- Install the skills together: they link to each other as siblings. `--skill <name> …` installs a subset; a convention skill needs the skills its Contract builds on.
- Update with `npx skills update -g`, or run the install command again. A pinned install is moved by installing another tag.
- A skill this repository has removed or renamed stays installed until it is removed: `npx skills remove <name> -g -y`.

Versions are git tags `v<major>.<minor>.<patch>` on `main` ([releases](https://github.com/yebali/yebali-coding-skills/tags)). The major number rises when a skill or a rule ID is renamed or removed, the minor when a skill or a rule is added, the patch for every other change.

For Go code, also install the community-standard skills `go-conventions` builds on — every `cxuu/golang-skills` skill except `go-functional-options`, which `GO-6` replaces. `go-conventions` prints this command when they are missing and never installs them itself.

```bash
npx skills add cxuu/golang-skills -g -y --skill go-code-review go-concurrency go-context go-control-flow go-data-structures go-declarations go-defensive go-documentation go-error-handling go-functions go-generics go-interfaces go-linting go-logging go-naming go-packages go-performance go-style-core go-testing
```

## Rules

Rules live in the `references/` of each convention skill. A prefix names one file, and the file's name says what its rules cover. Each file starts with a Hard Rules table that lists every rule on one line and links to its full text and example.

| Prefix | Skill | File | Area |
|---|---|---|---|
| `DOC` | `common-conventions` | `docs.md` | Structure of project docs |
| `TD` | `common-conventions` | `test-design.md` | Choosing test cases |
| `KTS` | `kotlin-conventions` | `style.md` | Syntax, imports, files, comments and KDoc, DTO names |
| `KTD` | `kotlin-conventions` | `design.md` | Intermediates, parameters, method shape, standard library, abstractions |
| `KTR` | `kotlin-conventions` | `runtime.md` | Time, logging, failure handling, coroutines, files |
| `KTT` | `kotlin-conventions` | `testing.md` | Test structure, assertions, mocks, parameterization |
| `ARC` | `spring-conventions` | `architecture.md` | Layout, dependency injection, plain option, threads and lifecycle |
| `CTL` | `spring-conventions` | `controller.md` | Controllers, wire DTOs, REST design, inbound adapters |
| `CLI` | `spring-conventions` | `client.md` | Outbound HTTP clients |
| `SVC` | `spring-conventions` | `service.md` | Services, Command/Result, exceptions and error codes, cross-domain communication, events |
| `TX` | `spring-conventions` | `transactions.md` | Transaction boundaries, external calls, locks |
| `PER` | `spring-conventions` | `persistence.md` | Repositories, queries, entities, migrations |
| `CFG` | `spring-conventions` | `configuration.md` | Environment placeholders and `@ConfigurationProperties` classes |
| `TST` | `spring-conventions` | `testing.md` | How a Spring-backed test is written |
| `COV` | `spring-conventions` | `test-coverage.md` | Which tests a suite needs |
| `GO` | `go-conventions` | `design.md` | Packages, dependencies, the HTTP boundary, interfaces, context, constructors, comments |
| `GOT` | `go-conventions` | `testing.md` | Assertions, case tables, fuzz tests, parallelism, time, test flags |

`rationale.md` says why a rule exists. `examples/` holds one worked example file per rule file. `conventions-audit.md` and `structure-audit.md` hold what the commands need beyond the rule text. A `⚠` marks a rule whose violation corrupts data, breaks the wire contract or misleads every reader.

A rule states one behavior for each condition it names: "when A, do X; when B, do Y". A framework skill states how a language rule applies under that framework (`spring-conventions` `architecture.md` §7).

A project's own instructions (`CLAUDE.md`, `AGENTS.md`, `docs/`) override these rules. List only the differences there, keyed by rule ID, and cite the skill for the rest. A rule of the project's own takes the project's own prefix, never one of the prefixes above.

## Lint

```bash
bash skills/kotlin-conventions/scripts/kotlin-lint.sh [a.kt b.kt]                         # Kotlin rules; no arguments = whole repository
bash skills/kotlin-conventions/scripts/blank-line-before-return.sh [--fix] [a.kt b.kt]    # KTS-7
bash skills/spring-conventions/scripts/spring-lint.sh [a.kt b.kt]                         # Spring rules
bash skills/go-conventions/scripts/go-lint.sh [--all] [--fix] [--list]                    # Go modules changed on the branch
bash skills/common-conventions/scripts/changed-files.sh [--all] '<path pattern>'          # files changed on the branch
```

Run them from anywhere inside the project's repository. The Kotlin and Spring lints print one `path:line: [ID] message` line per hit, exit 1 when anything is found and 2 when no source file was scanned; `BASE_PACKAGE=com.acme` sets the root package for the fully-qualified-name check. `go-lint.sh` lints a module that has no `golangci-lint` configuration with `skills/go-conventions/assets/golangci.yml`, and runs `govulncheck` when it is installed. A lint covers only the mechanically checkable subset of the rules.
