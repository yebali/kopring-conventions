---
name: rebase
description: Use when the user asks to rebase the current branch onto its base branch (리베이스, rebase, base 브랜치 최신으로 따라잡기, /rebase [<branch>]) in any repository and language.
---

# rebase

**Speak to the user in their language.** The Korean option labels below are the wording for a Korean-speaking user.

Rebase the current branch onto the latest commit of its base branch. The reference is `origin/<base>`, or the local `<base>` when that branch does not exist on the remote. Works in any repository; the language only decides the compile command of step 8. Runs no linter or formatter, and never commits.

```
/rebase [<branch>]
```

## Target branch

The argument — the branch to rebase onto (`develop` / `release` / `main`, etc.). **Use it only when the user gave one.** When empty, the target is the branch recorded for or found from the current branch (step 2) — never switch it to `develop` or another branch on your own.

## Steps

1. **Check for an in-progress rebase/merge**: run `git status` and check whether a rebase or merge is in progress. If so, stop immediately and report to the user — never start a new rebase on top of one.
2. **Resolve the target branch**: use the argument when given. Otherwise use `git config --get branch.<current branch>.gh-merge-base` when it is set (the start-dev-issue, start-qa-issue and start-hotfix-issue skills record the PR target there, and it outlives the reflog). Otherwise read the first line of the branch reflog, `git reflog show --format=%gs <current branch> | tail -1` → `branch: Created from <base>`, and strip a leading `origin/`. When the current branch is itself a shared branch (`main`, `master`, `develop`, `release`), the target is its own `origin/<current branch>`. When the base is unknown (`HEAD`/commit id, no reflog), do not guess — ask the user and stop.
3. **fetch**: `git fetch origin` — fetches **all branches** of the remote (refreshes every `origin/*` tracking ref, not one branch). If the fetch fails, report the error and stop. After a successful fetch, use `origin/<branch>` as the base ref when it exists, otherwise the local `<branch>`. When neither exists, report and stop.
4. **rebase**: `git rebase --autostash <base ref>`. `--autostash` stashes tracked changes before the rebase and re-applies them after it — do not run `git stash push` / `git stash pop` by hand (the stash stack is shared across worktrees).
5. **On a rebase conflict — ask, never resolve**: do not edit conflicted files, do not pick a side (`git checkout --ours/--theirs`), and do not run `--continue`, `--skip` or `--abort` before the user answers.
   - Report the commit being applied (`git log -1 --format='%h %s' REBASE_HEAD`), the conflicted files (`git diff --name-only --diff-filter=U`), and per file one line on what each side changed.
   - Ask with choices:
     - **해결했음 — 이어서 진행**: the user resolved the files. Check that no conflict markers are left (`grep -nE '^(<<<<<<<|>>>>>>>)( |$)' <files>`); if any are, say where and ask again. Otherwise `git add <those files>` and `GIT_EDITOR=true git rebase --continue`. A new conflict goes back to the start of this step.
     - **rebase 취소**: `git rebase --abort`, report, and stop.
   - With `--autostash`, git re-applies the stashed changes by itself once the rebase finishes — after `--continue` completes, or after `--abort`.
6. **Rebase succeeded but the autostash re-apply conflicted**: git prints `Applying autostash resulted in conflicts` and **keeps the stash entry** (message `autostash`); the changes are not lost. Report the conflicted files and ask the same way as step 5, without resolving anything:
   - **해결했음 — 이어서 진행**: check the markers as in step 5, then drop that entry — find it with `git stash list --format='%gd %gs'` and run `git stash drop stash@{<n>}` for the `autostash` entry. Never use a bare `git stash pop`/`drop`: other worktrees or sessions may have pushed entries to the same stack. Go on to step 7.
   - **여기서 멈춤**: leave the working tree and the stash entry as they are, report, and stop.
7. **Migration version collision check**: when the rebase brings in new migrations from the target branch, their **version numbers often collide** with the current branch's migrations — Flyway rejects two files with the same version, yet the rebase and the compile both pass. Skip this step when the repository has no Flyway-style files (`V<version>__<desc>.sql`); for another numbered migration tool (golang-migrate `000001_name.up.sql`, etc.) apply the same idea to its numbering. Find duplicate versions per directory (different directories may share a version; git-ignored build output is left out):
   ```bash
   git ls-files -co --exclude-standard | grep -E '(^|/)V[0-9][0-9._]*__[^/]*\.sql$' \
     | sed -E 's#^(.*/)?(V[0-9][0-9._]*)__[^/]*$#\1 \2#' | sort | uniq -d   # prints "<dir>/ V43"
   ```
   **If there are duplicates**: report the duplicated versions and files, and ask with choices whether to **rename the current branch's migration to the next free version** (`git mv V43__x.sql V44__x.sql`, keeping the SQL content) or leave it. If the user picks the rename, do it, say that it needs a new commit when the file was already committed (do not commit), and go on to **step 7-1**. If they leave it, go to step 8. **If there are none**, go straight to step 8.

7-1. **Update doc references to the renamed migration (only when a rename happened)**: changing only the version number in the file name breaks neither compilation nor tests, so any document that cites that number **silently points at a different migration**. For each renamed number, find the doc references and update them:
   ```bash
   # Find every doc that cites the old number (e.g. V95) of a renamed migration
   git grep -n --untracked "V95" -- '*.md'
   ```
   **Do not bulk-replace** — the same token may point at a *different* migration that the target branch brought in, so read each line's context and change only the lines that refer to my migration. Finish with a check that every migration file name cited in the docs exists:
   ```bash
   files=$(git ls-files -co --exclude-standard)
   git grep -hoE --untracked "V[0-9][0-9._]*__[a-zA-Z0-9_]+\.sql" -- '*.md' | sort -u | while read f; do
     echo "$files" | grep -qE "(^|/)$f$" || echo "❌ missing file: $f"
   done
   ```
   (Example placeholders such as `V43__x.sql`/`V44__x.sql` in this skill's own docs are a normal result of this check.) **Never commit** the doc changes — report the changed files and let the user stage them.
8. **Compile what changed**: find the build tool from the files at the repository root (and in the directories of the changed files, `git diff --name-only <base ref>...HEAD`) and compile main and test sources of what changed — no tests, no lint. Common commands:

   | Build file | Command |
   |---|---|
   | `settings.gradle(.kts)` / `build.gradle(.kts)` | `./gradlew :<module>:testClasses` per changed module (the `include(...)` lines of the settings file; commented-out ones do not count). When build logic (`buildSrc`, `gradle/`, the root build file) or a module others depend on changed, `./gradlew testClasses` |
   | `pom.xml` | `mvn -q test-compile` (`-pl <module> -am` for a changed module) |
   | `go.mod` | `go build ./... && go test -run '^$' ./...` in each changed Go module |
   | `Cargo.toml` | `cargo check --all-targets` |
   | `tsconfig.json` | `npx tsc --noEmit -p <tsconfig>` |

   When the repository documents its own build command (README, CONTRIBUTING, AGENTS.md), use that. When nothing compiles (Python, plain JavaScript, docs only, or a build tool not listed and not documented), skip this step and say so. On success go to step 9. On failure, report the failed command and the key error message (top 20 lines) and stop — do not try to fix the failure on your own (the rebase may have brought in changes that conflict semantically, so the user must decide).
9. **Final report (in Korean)**: number of rebased commits, the new base (base ref and its short SHA), the conflicts asked about and the answers, whether the autostash was re-applied cleanly (or kept in the stash), the migration check result (none / duplicates / renamed, and the number of doc references updated), and the compile result (commands run, or skipped and why).

## Notes

- A rebase rewrites history. When the current branch has already been pushed, say in the final report that a `git push --force-with-lease` is needed afterwards. Never force-push a shared branch (`main` / `master` / `develop` / `release`) in any form — use `--force-with-lease` only on your own work branch.
- When the current branch equals the target branch (e.g. `/rebase` on `develop`), the operation is close to a fast-forward against the remote and is allowed as is — it is harmless.
- Step 8 only compiles. It runs no tests, which are left to the PR CI, and no linter or formatter.
- **A migration version collision is the most common cause of post-rebase test failures.** When two branches add a migration with the same next number (`V43`, etc.), the rebase itself finishes cleanly (different files, so no conflict) but Flyway rejects the two files with the same version. The compile does not catch it (it surfaces only when the application or an integration test starts), so step 7 always checks up front instead of leaving it to be found in CI. When renaming, keep the SQL content and raise only the version number in the file name (also check that table/index names do not collide with the other migration). **A rename does not break the build, it only makes the docs stale** — the doc reference update of step 7-1 must go in the same change as the rename.
