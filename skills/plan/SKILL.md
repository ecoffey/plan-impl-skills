---
name: plan
description: >
  Create a high-level plan for implementing a feature, fixing a bug, or making
  a significant change. Use proactively when the user asks to implement, add,
  build, create, fix, refactor, or change something in the codebase.
argument-hint: "<description of what to implement or fix>"
allowed-tools:
  - Bash(bash ~/.claude/plugins/marketplaces/plan-impl-skills/skills/scripts/find-reference.sh:*)
  - Bash(bash ~/.claude/plugins/marketplaces/plan-impl-skills/skills/scripts/find-plans-dir.sh:*)
---

## Instructions

**DO NOT** enter built-in "Plan mode". Generate plan artifacts that the user
can review and edit directly.

### Step 0 — Load design philosophy

Run `bash ~/.claude/plugins/marketplaces/plan-impl-skills/skills/scripts/find-reference.sh PHILOSOPHY.md` to get the resolved path, then read that file. Use its principles throughout planning, and work through any Red Flags or Cross-Check checklists it defines when writing the plan.

### Step 1 — Resolve the plans directory

Run `bash ~/.claude/plugins/marketplaces/plan-impl-skills/skills/scripts/find-plans-dir.sh` to get the resolved plans directory. Use it (referred to as `<plans-dir>` below) everywhere `_plans/` is referenced in this skill.

### Step 2 — Create the plan file

Create `<plans-dir>/YYYY-MM-DD-HHmm-<slug>-high-level.md` using the current UTC
date and time (format `YYYY-MM-DD-HHmm`).

Write the user's original prompt verbatim into a `## Starting Prompt` section.

### Step 3 — Deep research

Research the relevant areas of the codebase thoroughly. Understand functions,
methods, types, tests, and how they relate. Read existing docs and plans for context.

Also identify which documentation files (README, ARCHITECTURE, DESIGN, CHANGELOG,
about pages, etc.) exist and whether they need updates to reflect the planned
changes. Note any affected sections.

### Step 4 — Write the high-level plan

Append a **§ High-level plan** section containing:
- Which modules change
- Mermaid diagrams of how data or UX will flow differently
- ASCII diagrams of any UI layout changes
- Code snippets for core domain objects (models, key function signatures,
  DB schema changes, etc.)
- A summary of what tests will be written or updated — list every test by name. If a test from an earlier plan is being deliberately removed or replaced, call it out explicitly with the reason. Do NOT silently drop planned tests when writing implementation detail.
- Which documentation files need updates and what sections are affected

### Skill authoring conventions

When the plan includes skill definitions (SKILL.md files) that reference other skills in their instructions or error messages, always use the fully qualified `/plugin:skill` name, not the bare `/skill` name. Example: `/plan-impl:handoff`, not `/handoff`.

### Step 5 — Cross Check

Do an adversarial cross check using any Red Flags or Cross-Check checklists present in the loaded PHILOSOPHY.md. For each item that applies to the proposed design, call it out explicitly in the plan with a note on how to mitigate or address it.

When the plan includes visual styling details (backgrounds, borders, colors, padding, font sizes), explicitly mark each one as **required** or **optional** in the plan. Required items must appear in the impl detail plan as concrete steps. Optional items must be explicitly labelled so the verifier can distinguish intentional omissions from accidents.

### Step 6 — Stop and wait

**STOP.** Tell the user the high-level plan is ready for review. Do NOT proceed
to implementation detail until the user gives an unambiguous go-ahead
(e.g. "go ahead", "looks good", "go").
