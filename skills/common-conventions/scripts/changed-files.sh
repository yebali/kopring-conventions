#!/usr/bin/env bash
# The files of a repository that match a pattern — the scope every convention skill and shared command starts
# from. Run from anywhere inside the repo.
#
#   bash changed-files.sh '<ERE>'         # the files changed on the current branch whose path matches <ERE>
#   bash changed-files.sh --all '<ERE>'   # every file of the repository whose path matches <ERE>
#   → stdout: repo-relative paths, one per line. Changed = committed since the base branch, modified in the
#     working tree (staged or not) or untracked; deletions are left out. Empty = nothing matches.
#   → stderr, without --all: `base: <branch>` (`base: none` when no integration branch exists; then only the
#     working tree and untracked files count). Exits 0, or 2 when the pattern is missing.
#
# Base: of develop, main, master and their origin/ copies, the one whose merge-base with HEAD has the fewest
# commits ahead — the branch this one forked from.
set -uo pipefail
all=0; pattern=""
for a in "$@"; do
  case "$a" in --all) all=1 ;; *) pattern=$a ;; esac
done
[ -n "$pattern" ] || { echo "usage: changed-files.sh [--all] '<ERE>'" >&2; exit 2; }
cd "$(git rev-parse --show-toplevel)" || exit 0

if [ "$all" = 1 ]; then
  git ls-files --cached --others --exclude-standard | while IFS= read -r f; do [ -f "$f" ] && printf '%s\n' "$f"; done
else
  cur=$(git rev-parse --abbrev-ref HEAD 2>/dev/null); base=""; basemb=""; best=-1
  for c in develop main master origin/develop origin/main origin/master; do
    git rev-parse --verify --quiet "$c" >/dev/null 2>&1 || continue
    [ "$c" = "$cur" ] && continue
    mb=$(git merge-base "$c" HEAD) || continue
    ahead=$(git rev-list --count "$mb..HEAD")
    if [ "$best" -lt 0 ] || [ "$ahead" -lt "$best" ]; then best=$ahead; base=$c; basemb=$mb; fi
  done
  echo "base: ${base:-none}" >&2
  { [ -n "$basemb" ] && git diff --diff-filter=d --name-only "$basemb..HEAD"
    git diff --diff-filter=d --name-only HEAD
    git ls-files --others --exclude-standard; }
fi | sort -u | grep -E -- "$pattern"
exit 0
