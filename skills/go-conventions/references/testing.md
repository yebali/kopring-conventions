# Go Testing

**Owns:** How a Go test is written and which tests a function needs: assertions, case tables, fuzz tests, parallelism, time and the test flags. **Read when:** Writing or changing a `*_test.go` file.

## 1. Hard Rules

| ID | Rule | Source |
|---|---|---|
| GOT-1 | Tests use `testing`, `net/http/httptest` and, for slices, maps and nested structs, `github.com/google/go-cmp/cmp`. No assertion or mock library (testify, gomock). A failure reads `Func(input) = got, want want` | Google Style Decisions "Assertion libraries", "Equality comparison and diffs"; Go Code Review Comments "Useful Test Failures" |
| GOT-2 | Choose cases by [TD-1](../../common-conventions/references/test-design.md#2-choosing-cases) and write them as a table run through `t.Run`, one name per case. An error case checks the error a caller branches on (`errors.Is`, `errors.As`), not its text | Go Wiki "TableDrivenTests" |
| GOT-3 | A function that parses or validates outside input has a fuzz test seeded with every table input, the error cases included. The fuzz body checks an invariant, not an exact output | go.dev/doc/security/fuzz |
| GOT-4 | Every `Test` function and every `t.Run` body calls `t.Parallel()` first; a `Fuzz` function has no such call. A test stays serial only for process-wide state, and one comment names it (`//nolint:paralleltest // os.Args`) | `testing` package doc |
| GOT-5 | Code that waits on time — timeouts, backoff, tickers, TTLs — is tested inside `synctest.Test`. No `time.Sleep` and no short real durations to wait for an effect | `testing/synctest` (Go 1.25+) |
| GOT-6 | Tests run with `go test -race -shuffle=on`, in the module's test target and when you verify a change | `go help testflag` |

## 2. Writing tests

**GOT-2 — choosing cases.** [TD-1](../../common-conventions/references/test-design.md#2-choosing-cases) says which cases a behavior needs. In Go the values that change an outcome at a limit include an empty slice or map, `nil` against the zero value, and integer overflow; a sequence of calls is exercised through the exported API; and the invariant of a function that reads outside input is the GOT-3 fuzz test.

A bug fix starts with the case that reproduces the reported failure through the exported API.

**GOT-3 — which functions.** Anything that takes a `string` or `[]byte` from outside the process: a header, a query value, a path or file name, file contents, a decoded message. It gets the fuzz test even when the table looks complete. A table holds the inputs someone thought of; the invariant runs on the rest. Typical invariants: no panic; on success the result stays inside the bounds the contract promises; decode after encode returns the input; the function errors exactly when an independent check says the input is invalid.

`go test` runs only the seeds. When the function changes, run the fuzzer: `go test -run='^$' -fuzz='^FuzzParse$' -fuzztime=60s ./internal/<pkg>`. A failure writes `testdata/fuzz/FuzzParse/<id>`. Fix the code and commit that file: every later `go test` replays it. When fixing the code is outside the task, report the input instead and leave the file out, because it turns every `go test` red.

**GOT-4 — what keeps a test serial.** `t.Setenv` and `t.Chdir` panic in a parallel test. Package-level variables, `os.Args`, signal handlers, a fixed port or a fixed path also make a test serial. Prefer `t.TempDir()`, port `0` and passed-in values, which keep the test parallel. A test in microseconds still calls `t.Parallel()`: the suite stays fast as it grows, and `-race` only catches a data race between tests that run at the same time.

**GOT-4 with GOT-5.** Call `t.Parallel()` on the test or subtest, then `synctest.Test` inside it. Inside the bubble, `T.Run`, `T.Parallel` and `T.Deadline` must not be called.

**GOT-5 — the bubble.** Time in the bubble is fake. It advances only when every goroutine in it is durably blocked, so `time.Since(start)` is exact and a 300 ms backoff takes no real time. `synctest.Wait()` waits until the bubble's goroutines settle. Channel operations, `select`, `sync.WaitGroup.Wait`, `sync.Cond.Wait` and `time.Sleep` block durably. A `sync.Mutex`, network or file I/O, a system call or a subprocess do not. Replace a network connection with `net.Pipe()`, and keep subprocess tests outside the bubble.

**GOT-6.** A `-shuffle=on` failure prints its seed; rerun with `-shuffle=<seed>` to reproduce it.

## 3. Example

A parser and a retry function, tested by GOT-2–GOT-5:

```go
func TestParse(t *testing.T) {
	t.Parallel()
	tests := []struct {
		name   string
		header string
		size   int64
		want   rangex.Range
	}{
		{"closed range", "bytes=0-499", 1000, rangex.Range{Start: 0, End: 499}},
		{"end clamped to the last byte", "bytes=900-5000", 1000, rangex.Range{Start: 900, End: 999}},
		{"suffix longer than the resource", "bytes=-5000", 1000, rangex.Range{Start: 0, End: 999}},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			t.Parallel()
			got, err := rangex.Parse(tt.header, tt.size)
			if err != nil || got != tt.want {
				t.Errorf("Parse(%q, %d) = %+v, %v; want %+v, nil", tt.header, tt.size, got, err, tt.want)
			}
		})
	}
}

func FuzzParse(f *testing.F) {
	f.Add("bytes=0-499", int64(1000))
	f.Add("bytes=900-5000", int64(1000))
	f.Add("bytes=-5000", int64(1000))
	f.Add("bytes=0-", int64(0)) // 표의 에러 케이스: 빈 리소스
	f.Fuzz(func(t *testing.T, header string, size int64) {
		if size < 0 {
			t.Skip("a resource size is never negative")
		}
		r, err := rangex.Parse(header, size)
		if err == nil && (r.Start < 0 || r.Start > r.End || r.End >= size) {
			t.Errorf("Parse(%q, %d) = %+v, which lies outside the resource", header, size, r)
		}
	})
}

func TestRetry_backsOffBetweenAttempts(t *testing.T) {
	t.Parallel()
	synctest.Test(t, func(t *testing.T) {
		calls := 0
		start := time.Now()
		err := rangex.Retry(t.Context(), 3, 100*time.Millisecond, func(context.Context) error {
			calls++
			return errors.New("flaky")
		})
		if err == nil || calls != 3 {
			t.Fatalf("Retry() = %v after %d calls, want an error after 3", err, calls)
		}
		if got, want := time.Since(start), 300*time.Millisecond; got != want {
			t.Errorf("Retry() waited %v, want %v", got, want)
		}
	})
}
```

The empty-resource seed is what lets the fuzzer reach `Parse("bytes=-1", 0)`, which returns `{Start:0 End:-1}` with no error. Seeded with the success rows alone, it ran 30 seconds without finding that input; with the seed it took 6.

## 4. Red flags

| Thought | Answer |
|---|---|
| "These tests take microseconds, so `t.Parallel()` adds nothing" | GOT-4. The call costs a line, and `-race` needs tests running at the same time |
| "Parallel subtests and synctest don't mix" | GOT-4 with GOT-5: `t.Parallel()` outside, `synctest.Test` inside |
| "The table already covers the input space, so fuzzing is overkill" | GOT-3. The table holds the inputs you thought of |
| "A short `time.Sleep` is enough here" | GOT-5 |
| "testify would make the assertions shorter" | GOT-1 |
