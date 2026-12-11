# Go conventions audit

**Owns:** What `check-conventions` and `check-tests` need to audit Go code beyond the rule text: how each rule reports and which findings need a design choice. **Read when:** One of those commands runs with Go files in scope.

The rules themselves are the Hard Rules tables of `design.md` and `testing.md`; this file never restates them.

## Detail sections to load

| Section | Load when the in-scope set contains |
|---|---|
| `testing.md` §2 | a `*_test.go` file, or a function that parses outside input or waits on time |

## Checks

- **Every Hard Rules row** — formatting, `go vet`, `golangci-lint` and `govulncheck` hits come from the `go-lint.sh` run; no agent re-reports them. With the GO-8 linter set that run covers the forbidden dependencies of GO-2 and GOT-1, GO-5, the error comparisons of GOT-2 and GOT-4; a hit is fixed by editing the code, never by a `//nolint` without the reason GO-8 asks for. Every row of `design.md` is agent-judged. `fix` when the rule decides the exact change — a `context.Context` that is not the first parameter named `ctx` (GO-5), a comment in the wrong language or a doc comment that does not start with the declared name (GO-7). `ask` when the change needs a design choice — a package renamed or split (GO-1), a dependency dropped (GO-2), HTTP code moved out of a domain package (GO-3), an interface moved to its consumer (GO-4), a stored `ctx` or functional options turned into a `Config` (GO-5, GO-6).

## Judgment queue

These findings are `ask`, never `fix`: a restructure under GO-1 to GO-6 · a module whose own `golangci-lint` configuration lacks a linter of `assets/golangci.yml` (GO-8, `all` mode) · a module whose test target does not run `-race -shuffle=on` (GOT-6, `all` mode) · any finding with no rule-backed change.

## Tests — for `check-tests`

- Every `GOT` row is judged on the `*_test.go` files: `fix` for a testify or gomock assertion → `testing` / `cmp` (GOT-1), a missing `t.Parallel()` (GOT-4), a `time.Sleep` wait in a test (GOT-5).
- A function GOT-3 names without a fuzz test, or a case TD-1 asks for that its table lacks (GOT-2), is a missing-test record: the test file, the rule ID, the function, and the cases to add one line each (`input → expected`). Test-writing units run one per Go module.
- In `all` mode, a module whose test target does not run `-race -shuffle=on` (GOT-6) is `ask`.
