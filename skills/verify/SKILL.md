---
name: verify
description: >
  Adversarially review the actual implementation against the high-level and
  implementation detail plans, surface deviations, and suggest what to persist.
  Use when the user wants to audit completed work, check for drift from the
  plan, or run a post-implementation review.
argument-hint: "[plan slug or path to a plan file]"
allowed-tools:
  - Bash(bash ${CLAUDE_PLUGIN_ROOT}/skills/scripts/plan-impl-config.sh:*)
  - Bash(date:*)
  - Bash(shasum:*)
  - Bash(bash ${CLAUDE_PLUGIN_ROOT}/skills/scripts/find-plan.sh:*)
  - mcp__plannotator__plannotator
  - mcp__plannotator__plannotator_inbox
---

## Configuration

!`bash ${CLAUDE_PLUGIN_ROOT}/skills/scripts/plan-impl-config.sh`

Current UTC time: !`date -u +%Y-%m-%d-%H%M`

Plan: !`bash ${CLAUDE_PLUGIN_ROOT}/skills/scripts/find-plan.sh $ARGUMENTS`

If any line above is not command output, run those commands yourself. Use these values
everywhere below. Mention any `warning=` lines to the user once.

## Instructions

### Step 1: Check the inputs

If `high_level` or `impl` is empty, stop and tell the user which plan file is missing.

Read `${CLAUDE_PLUGIN_ROOT}/skills/shared/REVIEW.md` now; Steps 4 and 5 use it.

### Step 2: Run the reviewer in a fresh context

You may have written this code; a reviewer that shares your reasoning is a weak adversary.
Spawn one `general-purpose` subagent with the Agent tool. Give it:
- the absolute paths of the high-level plan, the impl plan, and `reference.PHILOSOPHY.md`
- how to see the change: `git diff` against the commit before the work began if you know it,
  otherwise `git status` plus `git diff HEAD`, plus the plan's list of files
- this brief:

> Read both plans and PHILOSOPHY.md in full. From the plans, list the files meant to change, the
> behaviours, APIs and data structures that should change, explicit constraints ("do NOT use
> X"), and the tests and documentation updates required. Then compare against the actual code
> and report, adversarially (find real gaps; do not rubber-stamp):
> 1. **Deviations:** done differently than planned (unplanned files changed, planned files not
>    touched, different signatures or types, diverging logic, missing or extra behaviour).
> 2. **Omissions:** required tests not written, documentation skipped, impl-plan steps with no
>    corresponding change.
> 3. **Additions:** speculative code or features, refactors outside the stated scope.
> 4. **Red Flags:** any PHILOSOPHY.md Red Flag the new code introduces.
> For each finding give file:line, what the plan said, and what actually happened. Say "none"
> for an empty category. Do not edit any files.

### Step 3: Write the findings file

Write the subagent's findings to `<plans_dir>/<UTC time>-<slug>-verify.md`, grouped by the four
categories, each finding numbered. Do not change code, plans or config.

### Step 4: Lessons

Apply step 3 (Lessons) of REVIEW.md's **Reply** section (reusable lessons and where to persist them) to
the deviations and omissions, and keep the suggestions for the Report.

### Step 5: Report

Run REVIEW.md's **Report** with:
- kind: "verify findings"
- thread: the slug; files: the verify file
- summary: if `Status:` is `implemented`, open with "Implementation done:" and one sentence on
  what was built (this Report is the implementation-done message); then counts per category and
  the two or three findings that matter most
- the lesson suggestions from Step 4
- decisions: a `:::question-multi` listing each finding by number, asking which to act on
- on_answer: "fix the picked findings listed in `<verify file>`, following the impl plan and
  TESTING_STRATEGY.md, then set Status to verified and send a short Report saying what changed"

If there are no findings at all, set `Status:` to `verified` and send the Report without
decisions.

Do not change anything until the user says which findings to act on. When they do, act on
those, then set `Status:` to `verified`.
