# Go Design

**Owns:** Package layout, dependencies, the HTTP boundary, interfaces, `context.Context`, constructors, comments and the linter set. **Read when:** Editing any `*.go` file.

The community standard — Effective Go, Go Code Review Comments, the Google and Uber style guides — lives in the `cxuu/golang-skills` skills. The rules here decide only what that standard leaves open, so each is one line.

## 1. Hard Rules

| ID | Rule | Source |
|---|---|---|
| GO-1 | A package is named for the domain it provides, never for a layer (`controller`, `service`, `repository`) and never `util`, `common` or `helper`. Commands live in `cmd/<name>/`; a package other modules must not import lives under `internal/`. A test-helper package `<pkg>test` sits inside its package | go.dev "Organizing a Go module"; Google Style Decisions "Package names" |
| GO-2 | Standard library first, then a module already in `go.mod`. Add a dependency only when neither does the job in a few lines. No general helper libraries (`samber/lo` and the like) | Go Proverbs: "A little copying is better than a little dependency" |
| GO-3 | In a service, HTTP serving code (routes, handlers, middleware, response writing) stays in the transport package and an outbound HTTP client in its own client package. Domain packages take and return values, `io.Reader`/`io.Writer` and errors, and never import `net/http` | Team |
| GO-4 | The consumer defines an interface, and only when it needs a second implementation or a test double. A producer returns its concrete type | Go Code Review Comments "Interfaces" |
| GO-5 | A function that uses a `context.Context` takes it as its first parameter, named `ctx`. No struct stores one | `context` package doc; Go Code Review Comments "Contexts" |
| GO-6 | A constructor with more than three parameters takes a `Config` struct instead. No functional options | Google Style Best Practices "Option structure" (picked over variadic options) |
| GO-7 | Comments and doc comments are in Korean; error strings and log messages are in English. A doc comment starts with the declared name and a space (`// Parse 는 …`) and states what callers may rely on | Go Doc Comments; Go Code Review Comments "Doc Comments"; language: Team |
| GO-8 | A module's `golangci-lint` configuration enables at least the linters of [`assets/golangci.yml`](../assets/golangci.yml); a module without a configuration is linted with that file. A `//nolint` names its linter and its reason (`//nolint:paralleltest // os.Args`) | `go-linting` baseline; linters for GO-2, GO-5, GOT-1, GOT-2, GOT-4: Team |
