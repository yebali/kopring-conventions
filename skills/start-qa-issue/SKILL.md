---
name: start-qa-issue
description: Use when the user hands over a PLTF Jira issue found during QA or testing to fix on the release branch (QA 이슈 처리, QA 이슈 시작, 테스트 중 수정, release 브랜치에서 수정, 릴리스 이슈 작업 시작) — creates the worktree on a bugfix/ branch from origin/release and drafts the implementation plan as a local HTML page the user comments on; also when the user pastes '[계획 의견] …' copied from that page.
---

# start-qa-issue

Fix a PLTF issue found during QA (testing) on `release`. Read the **start-dev-issue skill (`start-dev-issue/SKILL.md`)** first and follow its procedure unchanged, with the values of the `start-qa-issue` row of its command table. The implementation plan follows steps 5–7 of that skill too: build `<src>/plans/<issue key>/plan.html` from that skill's `references/plan.html` template, open it in the browser, apply the `[계획 의견]` the user leaves on it, and get the user's approval. Never write the plan as chat text.

```
/start-qa-issue <issue URL | PLTF-123 | 123>
/start-qa-issue <'[계획 의견] …' copied from the plan document>   # refine the plan (start-dev-issue step 7)
```
