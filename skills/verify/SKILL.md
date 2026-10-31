---
name: verify
description: >
  Adversarially review the actual implementation against the high-level and
  implementation detail plans, surface deviations, and suggest what to persist.
  Use when the user wants to audit completed work, check for drift from the
  plan, or run a post-implementation review.
argument-hint: "[path to plan file or plan slug]"
allowed-tools:
  - Bash(bash ~/.claude/plugins/marketplaces/plan-impl-skills/skills/scripts/find-reference.sh:*)
  - Bash(bash ~/.claude/plugins/marketplaces/plan-impl-skills/skills/scripts/find-plans-dir.sh:*)
---

## Instructions

### Step 0 — Load design philosophy

Run `bash ~/.claude/plugins/marketplaces/plan-impl-skills/skills/scripts/find-reference.sh PHILOSOPHY.md` to get the resolved path, then read that file. Use any Red Flags or Cross-Check checklists it defines as an active checklist during the adversarial review in Step 3.

### Step 1 — Resolve the plans directory

Run `bash ~/.claude/plugins/marketplaces/plan-impl-skills/skills/scripts/find-plans-dir.sh` to get the resolved plans directory. Use it (referred to as `<plans-dir>` below) everywhere `_plans/` is referenced in this skill.

### Step 2 — Locate the plans

Find the relevant high-level and implementation detail plan files:
- If `$ARGUMENTS` is given, use it as the slug or path to locate both files.
- Otherwise, use the most recently modified pair in `<plans-dir>` (matching
  `*-high-level.md` and its corresponding `*-impl.md`).

Read both plan files in full.

### Step 3 — Understand intended scope

From the plans, extract:
- The list of files intended to be touched
- The specific behaviours, APIs, and data structures that should change
- Any explicit constraints or decisions recorded (e.g. "do NOT use X")
- Documentation and test updates that were required

### Step 4 — Adversarial review of the implementation

Compare the plans against what was actually done. Look hard for:

**Deviations (things done differently than planned)**
- Files changed that weren't in the plan, or plan files not touched
- Interfaces, types, or function signatures that differ from the plan
- Logic that diverges from the specified approach
- Missing or extra behaviour

**Omissions (things the plan required that weren't done)**
- Required tests not written
- Documentation updates skipped or incomplete
- Steps listed in the impl plan that have no corresponding code change

**Additions (things done beyond the plan's scope)**
- Speculative code or features not asked for
- Refactors or cleanups outside the stated scope

Be thorough and adversarial — the goal is to find real gaps, not to rubber-stamp the work.

### Step 5 — Present findings

Present a structured report with three sections:
1. **Deviations** — what was done differently and why it may matter
2. **Omissions** — what was skipped
3. **Additions** — what was added beyond scope

For each finding, include: the specific location (file:line if applicable), what the plan said, and what actually happened.

If there are no findings in a section, say so explicitly.

**Ask the user:** which findings (if any) they want to act on, and how.

### Step 6 — Identify reusable lessons

Review the deviations and omissions holistically. For each, ask: **is this a one-off or a pattern that could recur?**

For any reusable lesson, suggest (but do not automatically make) the appropriate update:

| Lesson type | Suggested destination |
|---|---|
| How plans should be written or structured | The `plan` or `implement` skill in `~/.claude/skills/` |
| General coding style, workflow, or process preferences | `~/CLAUDE.md` (global preferences) |
| Project-specific conventions or constraints | `AGENTS.md` in the project root |
| Non-obvious project context or decisions | Project memory in `.claude/memory/` |

Present these suggestions clearly. **Ask the user** what, if anything, they want to persist.

### Step 7 — Stop and wait

**STOP.** Do not make any changes — to code, plans, or config — until the user gives explicit direction on what to act on.
