---
name: go-conventions
description: Use when writing, reviewing, refactoring or testing Go code — *.go and *_test.go files, go.mod, packages under internal/, constructors, context.Context parameters, interfaces, HTTP handlers, table-driven tests, t.Parallel, fuzz tests, testing/synctest, slow or flaky Go tests, or golangci-lint and go vet failures.
---

# go-conventions

Go conventions for a team without a Go specialist: follow the community standard and decide only what it leaves open. The standard lives in the `cxuu/golang-skills` skills (Effective Go, Go Code Review Comments, the Google and Uber style guides). The rules in `references/` hold this team's choices and the test practices those skills leave out. `<go-conventions>` below means this skill's directory, and `<common-conventions>` the directory of the `common-conventions` skill installed beside it.

## First: check that the standard skills are installed

At the start of a Go task, look for `go-style-core` and `go-testing` in your available skills. If either is missing, tell the user, before the task's result, that the Go standard skills are not installed and give them this command to run:

```bash
npx skills add cxuu/golang-skills -g -y --skill go-code-review go-concurrency go-context go-control-flow go-data-structures go-declarations go-defensive go-documentation go-error-handling go-functions go-generics go-interfaces go-linting go-logging go-naming go-packages go-performance go-style-core go-testing
```

Then do the task with the `GO` rules alone. The user runs the command, not you: a skill runs with the agent's full permissions, so a person reads it before it is installed. Say it once per session.

## Before writing code

| You are touching | Read |
|---|---|
| any `*.go` | [design.md](references/design.md) — `GO` |
| a `*_test.go`, or code that parses outside input or waits on time | [testing.md](references/testing.md) — `GOT`, with [TD-1](../common-conventions/references/test-design.md#2-choosing-cases) for which cases a test covers |

## Tests for the change

A change that adds or alters behavior carries its tests in the same change: a case table chosen by TD-1 (GOT-2), a fuzz test for a function that reads outside input (GOT-3), `synctest` for code that waits on time (GOT-5). Run them with the GOT-6 flags and report the actual result.

## Rule IDs

| Prefix | Document | Area |
|---|---|---|
| `GO` | `references/design.md` | Packages, dependencies, the HTTP boundary, interfaces, context, constructors, comments, the linter set |
| `GOT` | `references/testing.md` | Assertions, case tables, fuzz tests, parallelism, time, test flags |

A prefix names one document.

## Precedence

1. The project's own instructions (`CLAUDE.md`, `AGENTS.md`, `docs/`) override this skill.
2. This skill overrides the `cxuu/golang-skills` skills and other general-purpose skills. A conflict is settled here; add a row when a new one appears.

| External instruction | Wins | How to apply |
|---|---|---|
| `go-functional-options` — variadic `With…` options for a constructor | GO-6 | A `Config` struct. The install command above leaves that skill out |
| `go-linting` — its `golangci.yml` and minimum linter list | GO-8 | `assets/golangci.yml` here: that baseline plus the linters that check the `GO` and `GOT` rules |
| `go-style-core` — a soft line limit of 99 characters | The module's lint config | Wrap where `golangci-lint` (`lll`) says; no limit when the module sets none |
| ponytail — "one small test or an assert-based self-check" | GOT-2 · GOT-3 | A table of the GOT-2 cases and a fuzz test for each parser. ponytail's minimum is a floor |

## Checking code

**Before you say done** on a Go change: `go-lint.sh` exits 0 and `go test -race -shuffle=on` passes in every module you touched. Exit 2 means a tool or `common-conventions` is missing — report it, never read it as clean.

```bash
bash <go-conventions>/scripts/go-lint.sh          # Go modules changed on this branch, as their CI lints them
bash <go-conventions>/scripts/go-lint.sh --all    # every module; --fix runs gofmt -w on the in-scope files first
bash <go-conventions>/scripts/go-lint.sh --list   # only print the in-scope .go files (with --all: every one)
go test -race -shuffle=on ./...                   # GOT-6, from the module root
```

Run the script from the project's repository. Per module it runs `make lint` when the Makefile has that target, otherwise `gofmt -l`, `go vet` and `golangci-lint run` — with the module's own configuration, or with [`assets/golangci.yml`](assets/golangci.yml) (the GO-8 linter set) when the module has none. It then runs `govulncheck ./...` when that tool is installed; a vulnerability it reports fails the module, and without the tool the output says it was skipped. Exit 0 is clean or `no Go module in scope`, 1 a module failed, 2 a tool is missing. `vendor/`, `build/` and `testdata/` are out of scope, and `--list` also leaves out generated files (`// Code generated … DO NOT EDIT.`). An audit that also fixes is the `check-conventions` skill.

## Contract

| Field | Value |
|---|---|
| Applies when | The repository holds a `go.mod` |
| Builds on | `common-conventions` |
| In-scope files | `bash <go-conventions>/scripts/go-lint.sh --list [--all]` — `*.go` and `*_test.go` outside `build/`, `vendor/` and `testdata/`, without generated files |
| Code rules | `references/design.md` |
| Test rules | `references/testing.md`; case selection by `common-conventions` TD-1 |
| Conventions audit | `references/conventions-audit.md` |
| Structure audit | — |
| Lint | Report: `scripts/go-lint.sh` (`--all` for every module; exit 0 clean or no Go module in scope, 1 a module failed — a lint hit or a reported vulnerability, 2 a tool missing). Fix: `scripts/go-lint.sh --fix` runs `gofmt -w`; every other hit is edited by hand |
| Build and test | `go test -race -shuffle=on ./<pkg>/...` from the module root, on the edited packages |
| Docs profile | Modules: each directory with a `go.mod`; packages under `cmd/` and `internal/`. Versions: `go.mod`. Configuration keys: environment reads (`os.Getenv`, an env-tagged config struct) and flags. Commands: `Makefile` targets and `go` commands |
