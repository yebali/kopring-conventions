# yebali-coding-skills

Coding conventions and workflow commands as agent skills. This file describes the repository: its layout, how skills may link to each other, and how to change one. What each skill does, the rule prefixes and the lint commands are in [README.md](README.md).

## Project structure

```
skills/
  common-conventions/   SKILL.md, references/{docs,test-design,rationale}.md, scripts/changed-files.sh
  kotlin-conventions/   SKILL.md, references/{style,design,runtime,testing,conventions-audit,rationale}.md, references/examples/, scripts/
  spring-conventions/   SKILL.md, references/{architecture,controller,client,service,transactions,persistence,configuration,testing,test-coverage,conventions-audit,structure-audit,rationale}.md, references/examples/, scripts/
  go-conventions/       SKILL.md, references/{design,testing,conventions-audit}.md, assets/golangci.yml, scripts/
  coding-workflow/      SKILL.md
  check-conventions/    SKILL.md
  check-tests/          SKILL.md
  check-structure/      SKILL.md
  sync-docs/            SKILL.md
  start-dev-issue/      SKILL.md, references/plan.html
  start-qa-issue/       SKILL.md
  start-hotfix-issue/   SKILL.md
  rebase/               SKILL.md
```

| Path | Holds |
|---|---|
| `skills/<name>/SKILL.md` | The skill: its frontmatter `name` equals the folder name. For a convention skill it also carries the `## Contract` table |
| `skills/<name>/references/` | Rule files (one prefix per file, named for what the rules cover), `conventions-audit.md`, `structure-audit.md`, `rationale.md`, `examples/` |
| `skills/<name>/scripts/` | Lint and listing scripts, with their self-check in `scripts/tests/run.sh` |
| `skills/<name>/assets/` | Files a script or a project uses as they are (`golangci.yml`) |
| `README.md` | The skills, for someone who installs and uses them |
| `AGENTS.md` | The repository, for someone who changes it |

The installer only discovers skills under `skills/` when the repository root has no `SKILL.md`, so keep it that way. Skills link to each other as siblings (`../<skill>/`):

- a language skill links to `common-conventions`; a framework skill to its language skill and to `common-conventions`;
- `coding-workflow` and the commands link to `common-conventions` and to each other, and reach a language or framework skill only through its Contract;
- a language skill never links to a framework skill or to another language.

## Commands

```bash
for s in common kotlin spring go; do bash skills/$s-conventions/scripts/tests/run.sh; done   # self-check of the scripts
```

## Changing a skill

Edit and commit here, push to `main`, tag the version, then install it in each place that uses the skills ([README.md § Install](README.md#install)). Do not edit an installed copy.

```bash
git tag v<major>.<minor>.<patch> && git push origin main --tags   # after the commit; the current version is `git describe --tags --abbrev=0`
```

Raise the major number when a skill or a rule ID is renamed or removed, the minor when a skill or a rule is added, the patch for every other change, and update the tag in README's pinned install example. The tag is the only record of a version: there is no changelog.

The skills must work in every project of their language or framework, not only in the project a change came from. A rule taken from a consuming project's documentation stays only when it holds for any such project and agrees with the other skills here. A choice that holds only in that project stays in its own documentation, which overrides the skill there anyway.

Every skill and command is written in English: `SKILL.md`, references, templates' instructions, script comments and script messages. Korean stays only where the text is used as it is written — a phrase in a `description` that a Korean request matches, text a tool produces or parses (`[계획 의견]`), wording or option labels shown to a Korean-speaking user, and the Korean comment examples and lint patterns a rule is about.

The files state the conventions as they are now. How a rule read before, and why it changed, is the commit history.

### Adding a language or a framework

Add one convention skill, named for the language or framework, with a `## Contract` table in its `SKILL.md` ([the fields](skills/common-conventions/SKILL.md#the-contract-of-a-convention-skill)): its rule files, its test rule files, a `conventions-audit.md`, optionally a `structure-audit.md`, its in-scope listing command (built on `changed-files.sh`), its lint, its build and test commands and its docs profile. `coding-workflow` and the commands pick it up from the Contract; none of them is edited. Then add its prefixes to the Rules table above and the skill to the Skills and Layout sections.

A framework skill names the language skill it builds on, and states in one section how each language rule applies under the framework.

The `cxuu/golang-skills` install command appears above and in `go-conventions`; change both together.

### Adding or changing a rule

- State when the rule applies, what behavior it protects and how a reader can verify it. Use roles such as producer, consumer or resource owner in rules, examples and rationale. Keep names of consuming projects, their types, paths and commands in those projects' documentation. Name a framework or tool when the rule depends on its behavior.
- Put the rule in the file whose name covers it, in the lowest layer where it holds: a rule true of every Kotlin project is not a Spring rule.
- Write a behavior that differs by situation as conditions, each with its own behavior, inside the rule.
- A new rule takes its prefix's highest number + 1, and adds its Hard Rules row, its detail paragraph and a `rationale.md` entry; an example only when the shape is unfamiliar.
- Before adding a check to a lint script, run it read-only on a real codebase and read the hits. A check whose hits are mostly false positives stays an agent judgment, not a lint check.

### Evaluating agent guidance

When a maintenance mistake recurs, try a short project instruction that points to the owner, the behavior at risk and the smallest check that would catch it. Keep concrete names and commands with the project. A candidate for a shared skill should still make sense with a different domain and toolchain, subject to any technology the rule explicitly requires.

One way to evaluate the instruction is to compare it with the current guidance on separate copies of the same revision, using the same model, tools and time budget. Prepare the acceptance checks in advance. Give each run an initial change, then reveal a follow-up that relies on an existing guarantee. Compare regressions, unrelated policies that needed edits, reviewer rework and execution cost. Repeat if the outcome varies. Improvement in that project supports keeping its local guidance. Reproducing the benefit in another project supports promotion to the shared skill.
