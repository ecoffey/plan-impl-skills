---
name: plan
description: >
  Create a high-level plan for implementing a feature, fixing a bug, or making
  a significant change. Use proactively when the user asks to implement, add,
  build, create, fix, refactor, or change something in the codebase.
argument-hint: <description of what to implement or fix>
---

## Instructions

**DO NOT** enter built-in "Plan mode". Generate plan artifacts that the user
can review and edit directly.

### Step 1 — Create the plan file

Create `_plans/YYYY-MM-DD-HHmm-<slug>-high-level.md` using the current UTC
date and time (format `YYYY-MM-DD-HHmm`).

Write the user's original prompt verbatim into a `## Starting Prompt` section.

### Step 2 — Deep research

Research the relevant areas of the codebase thoroughly. Understand functions,
methods, types and how they relate. Read existing docs and plans for context.

Also identify which documentation files (README, ARCHITECTURE, DESIGN, CHANGELOG,
about pages, etc.) exist and whether they need updates to reflect the planned
changes. Note any affected sections.

### Step 3 — Write the high-level plan

Append a **§ High-level plan** section containing:
- Which modules change
- Mermaid diagrams of how data or UX will flow differently
- ASCII diagrams of any UI layout changes
- Code snippets for core domain objects (models, key function signatures,
  DB schema changes, etc.)
- Which documentation files need updates and what sections are affected

### Step 4 — Stop and wait

**STOP.** Tell the user the high-level plan is ready for review. Do NOT proceed
to implementation detail until the user gives an unambiguous go-ahead
(e.g. "go ahead", "looks good", "go").
