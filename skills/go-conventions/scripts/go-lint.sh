#!/usr/bin/env bash
# Lints the Go modules of a repository the way its CI does — the go-conventions done step and the Go pass of
# check-conventions run it. Run from anywhere inside the repo.
#
#   bash go-lint.sh           # the modules holding a .go file changed on this branch
#   bash go-lint.sh --all     # every module (a directory with go.mod, outside build/ and vendor/)
#   bash go-lint.sh --fix     # first gofmt -w the in-scope .go files, then lint
#   bash go-lint.sh --list    # print the in-scope .go files, one per line, without generated ones; lint nothing
#
# In scope: .go files outside build/, vendor/ and testdata/ — changed on this branch, or every one with --all.
# The file list comes from common-conventions' changed-files.sh, which owns the base-branch detection.
#
# Per module: `make -C <module> lint` when its Makefile has a `lint:` target (what CI calls), otherwise
# `gofmt -l .`, `go vet ./...` and `golangci-lint run` — with the module's own .golangci.y*ml, or with
# ../assets/golangci.yml (the GO-8 linter set) when the module has none. Then `govulncheck ./...` when
# govulncheck is installed; without it the module's output says `govulncheck: not installed — skipped`.
#   → stdout: `== <module>` and the tool output per module, then `total: <failed modules>`.
#   → exit 0 clean or no Go module in scope (stdout says `no Go module in scope`), 1 a module failed (a lint
#     hit, or a vulnerability govulncheck reports), 2 a tool is missing (go, gofmt, golangci-lint, make) or
#     common-conventions is not installed — never read exit 2 as clean.
set -uo pipefail
all=0; fix=0; list=0
for a in "$@"; do
  case "$a" in --all) all=1 ;; --fix) fix=1 ;; --list) list=1 ;; *) echo "unknown argument: $a" >&2; exit 2 ;; esac
done

moduleof() { # nearest directory upward holding go.mod, or nothing
  local d; d=$(dirname "$1")
  while [ "$d" != "." ] && [ "$d" != "/" ]; do
    [ -f "$d/go.mod" ] && { printf '%s\n' "$d"; return; }
    d=$(dirname "$d")
  done
  [ -f go.mod ] && printf '.\n'
}

here=$(cd "$(dirname "$0")" && pwd -P)
cf=$here/../../common-conventions/scripts/changed-files.sh
[ -f "$cf" ] || { echo "go-lint: common-conventions is not installed beside go-conventions" >&2; exit 2; }
cd "$(git rev-parse --show-toplevel)" || exit 2

if [ "$all" = 1 ]; then
  files=$(bash "$cf" --all '\.go$' | grep -vE '(^|/)(build|vendor|testdata)/')
  modules=$(bash "$cf" --all '(^|/)go\.mod$' | grep -vE '(^|/)(build|vendor)/' | xargs -n1 dirname 2>/dev/null | sort -u)
else
  files=$(bash "$cf" '\.go$' 2>/dev/null | grep -vE '(^|/)(build|vendor|testdata)/')
  modules=$(for f in $files; do moduleof "$f"; done | sort -u)
fi

if [ "$list" = 1 ]; then
  for f in $files; do grep -qE '^// Code generated .* DO NOT EDIT\.$' "$f" || printf '%s\n' "$f"; done
  exit 0
fi
[ -z "$modules" ] && { echo "no Go module in scope"; exit 0; }
for t in go gofmt; do command -v "$t" >/dev/null || { echo "missing tool: $t" >&2; exit 2; }; done

if [ "$fix" = 1 ] && [ -n "$files" ]; then
  # shellcheck disable=SC2086
  gofmt -w $files
fi

failed=0
for m in $modules; do
  echo "== $m"; ok=1
  if [ -f "$m/Makefile" ] && grep -qE '^lint:' "$m/Makefile"; then
    command -v make >/dev/null || { echo "missing tool: make" >&2; exit 2; }
    make -s -C "$m" lint || ok=0
  else
    (cd "$m" && out=$(gofmt -l .) && [ -z "$out" ] || { echo "gofmt: $out"; exit 1; }) || ok=0
    (cd "$m" && go vet ./...) || ok=0
    command -v golangci-lint >/dev/null || { echo "missing tool: golangci-lint" >&2; exit 2; }
    if ls "$m"/.golangci.y*ml >/dev/null 2>&1; then (cd "$m" && golangci-lint run) || ok=0
    else (cd "$m" && golangci-lint run --config "$here/../assets/golangci.yml") || ok=0; fi
  fi
  if command -v govulncheck >/dev/null; then
    (cd "$m" && govulncheck ./...); rc=$?
    # exit 3 = vulnerabilities found; any other failure (no network, no database) is reported, not counted
    if [ "$rc" = 3 ]; then ok=0; elif [ "$rc" != 0 ]; then echo "govulncheck: could not run (exit $rc)"; fi
  else
    echo "govulncheck: not installed — skipped"
  fi
  [ "$ok" = 1 ] || failed=$((failed + 1))
done
echo "total: $failed"
[ "$failed" = 0 ]
