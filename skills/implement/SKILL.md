---
name: implement
description: >
  Create an implementation detail plan from an approved high-level plan, or
  execute an approved implementation detail plan using TDD.
disable-model-invocation: true
argument-hint: "[path to plan file]"
allowed-tools:
  - Bash(bash ~/.claude/plugins/marketplaces/plan-impl-skills/skills/scripts/find-reference.sh:*)
---

## Instructions

### Step 0 — Load references

For each reference file, run the resolver and read the result:

```
bash ~/.claude/plugins/marketplaces/plan-impl-skills/skills/scripts/find-reference.sh PHILOSOPHY.md
bash ~/.claude/plugins/marketplaces/plan-impl-skills/skills/scripts/find-reference.sh IMPLEMENTATION_STRATEGY.md
bash ~/.claude/plugins/marketplaces/plan-impl-skills/skills/scripts/find-reference.sh TESTING_STRATEGY.md
```

Apply these throughout both phases: use PHILOSOPHY.md and RED_FLAGS.md to guide design decisions; follow IMPLEMENTATION_STRATEGY.md and TESTING_STRATEGY.md during Phase B execution.

Determine the current phase by reading the most recent plan in `_plans/`
(or the file at $ARGUMENTS if provided).

### Phase A — High-level plan approved, no implementation detail yet

Create a new file at `_plans/YYYY-MM-DD-HHmm-<slug>-impl.md` with a
**§ Implementation Detail** section containing:
- Exhaustive step-by-step instructions
- Every file touched with exact code snippets
- Test cases to add, remove, or update
- Documentation updates: for each affected doc file (README, DESIGN,
  ARCHITECTURE, CHANGELOG, about pages, etc.), list the specific sections
  to add, remove, or revise, with draft content or clear descriptions of
  the changes
- Code comment updates

Must be specific enough to execute without asking questions.

**CLI and external tool flags:** When a plan references specific CLI flags or
output formats for external tools (e.g. `--json`, `--format`, subcommand
names), verify them against `--help` before writing code that depends on them.
Do not assume flag names or output shapes from documentation or prior
knowledge — run the tool and check. Record verified shapes in the plan as
notes (e.g. "verified: `qmd search --json` returns `file`, `title`, `snippet`,
`score`") so Phase B does not re-discover them.

**CROSS CHECK**: Re-read the high level plan and the implementation plan you just wrote
and make sure they are consistent with each other. Be thorough. Fix any issues
you find in the implemenation plan, and share them with the user. If there is ambiguity,
ask the user what they want to do.

**STOP.** Tell the user the implementation detail is ready for review.
Do NOT proceed until the user gives an unambiguous go-ahead.

### Phase B — Implementation detail approved

Execute the plan following the strategy defined in IMPLEMENTATION_STRATEGY.md and TESTING_STRATEGY.md loaded in Step 0.

Do **NOT** run `git add` or `git commit` unless the user explicitly asks.

#### Post Implementation Verification

Once the implemenation is finished spawn run the "/verify" skill.
