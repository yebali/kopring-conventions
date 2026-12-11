---
name: start-hotfix-issue
description: Use when the user hands over a PLTF Jira issue to fix as a hotfix on the released version (핫픽스, hotfix, 핫픽스 이슈 시작, 운영 긴급 수정, 배포된 버전 수정) — picks or creates the hotfix/v<version> branch, creates the worktree on a bugfix/ branch from it and drafts the implementation plan as a local HTML page the user comments on; also when the user pastes '[계획 의견] …' copied from that page.
---

# start-hotfix-issue

Work on a PLTF issue that fixes the released version (`main`) as a hotfix. Choose or create the hotfix branch `hotfix/v<version>`, then read the **start-dev-issue skill (`start-dev-issue/SKILL.md`)** first and follow its procedure unchanged, with the values of the `start-hotfix-issue` row of its command table. The implementation plan follows steps 5–7 of that skill too: build `<src>/plans/<issue key>/plan.html` from that skill's `references/plan.html` template, open it in the browser, apply the `[계획 의견]` the user leaves on it, and get the user's approval. Never write the plan as chat text.

```
/start-hotfix-issue <issue URL | PLTF-123 | 123>
/start-hotfix-issue <'[계획 의견] …' copied from the plan document>   # refine the plan (start-dev-issue step 7); the hotfix branch is not chosen again
```

## Choosing the hotfix branch
Do this after step 2 of start-dev-issue (read the issue) and before step 3 (create the worktree).

```bash
R=${PLATFORM_SRC:-$HOME/Documents/source}/platform-backend
git -C "$R" fetch origin --prune || exit 1   # drop deleted remote branches from the list
git -C "$R" fetch origin --tags || exit 1    # fetched apart: with --prune, tags that exist only locally would be deleted
for b in $(git -C "$R" for-each-ref --format='%(refname:lstrip=3)' 'refs/remotes/origin/hotfix/v*'); do
  git -C "$R" rev-parse -q --verify "refs/tags/${b#hotfix/}" >/dev/null || echo "in progress: $b"
done
echo "latest tag: $(git -C "$R" tag -l 'v*' --sort=-v:refname | head -1)"
```

- A hotfix in progress is a remote `hotfix/v<version>` whose tag `v<version>` does not exist. A hotfix with its tag is released; its branch is not used even when it remains.
- One in progress: use that branch as the base. Do not ask; show it in the one line of step 2.
- Several in progress: ask which one to use, as choices (Claude Code: `AskUserQuestion`; without such a tool, write a numbered list in the chat and wait for the answer).
- None in progress: ask for the hotfix version, as choices (Claude Code: `AskUserQuestion`; without such a tool, a numbered list in the chat). The first choice is the latest tag with its patch number raised by one (`v1.0.3` after `v1.0.2`), marked as recommended; another version is taken as free text. A version has the form `v<number>.<number>.<number>`. Create the remote branch for that version from `origin/main`:

```bash
v=v1.0.3; hb="hotfix/$v"
git -C "$R" fetch origin main || exit 1
git -C "$R" rev-parse -q --verify "refs/tags/$v" >/dev/null && { echo "STOP: tag $v already exists"; exit 1; }
git -C "$R" ls-remote --exit-code --heads origin "$hb" >/dev/null && { echo "STOP: origin/$hb already exists"; exit 1; }
git -C "$R" push origin "refs/remotes/origin/main:refs/heads/$hb" || exit 1
git -C "$R" fetch origin "$hb"
```

  - The branch is created on the remote because other people send PRs to it too; no local branch is created. The user's answer choosing the version is the approval for this push. It is the one push that start-dev-issue's "Never" list allows.
  - On STOP, delete nothing. Show what collides and ask for another version.

Continue from step 3 of start-dev-issue with the chosen `hotfix/v<version>` as the base and the PR target.
