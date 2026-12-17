---
name: plan
description: >
  Create a high-level plan for a change that spans multiple files or modules, or
  needs design decisions. Use when the user asks for a plan, or asks to build or
  change something non-trivial. Not for one-line fixes or small edits.
argument-hint: "<description of what to implement or fix>"
allowed-tools:
  - Bash(bash ${CLAUDE_PLUGIN_ROOT}/skills/scripts/plan-impl-config.sh:*)
  - Bash(date:*)
  - Bash(shasum:*)
  - mcp__plannotator__plannotator
  - mcp__plannotator__plannotator_inbox
---

## Configuration

!`bash ${CLAUDE_PLUGIN_ROOT}/skills/scripts/plan-impl-config.sh`

Current UTC time: !`date -u +%Y-%m-%d-%H%M`

If either line above is not command output, run `bash ${CLAUDE_PLUGIN_ROOT}/skills/scripts/plan-impl-config.sh`
and `date -u +%Y-%m-%d-%H%M` yourself. Use these values everywhere below. Mention any `warning=`
lines to the user once.

## Instructions

**DO NOT** enter built-in "Plan mode". Generate plan artifacts that the user can review and
edit directly.

### Step 0: Load design philosophy

Read the file at `reference.PHILOSOPHY.md`. Use its principles throughout planning, and work
through any Red Flags or Cross-Check checklists it defines when writing the plan.

### Step 1: Create the plan file

Create `<plans_dir>/<UTC time>-<slug>-high-level.md`, where `<slug>` is a short kebab-case
summary of the work. Start it with:

```markdown
# <Title>

Status: draft

## Starting Prompt

<the user's original prompt, verbatim>
```

### Step 2: Deep research

Research the relevant areas of the codebase thoroughly. Understand functions, methods, types,
tests, and how they relate. Read existing docs and plans for context.

Also identify which documentation files (README, ARCHITECTURE, DESIGN, CHANGELOG, about pages,
etc.) exist and whether they need updates to reflect the planned changes. Note any affected
sections.

### Step 3: Write the high-level plan

Append a **§ High-level plan** section containing:
- Which modules change
- Mermaid diagrams of how data or UX will flow differently
- ASCII diagrams of any UI layout changes
- Code snippets for core domain objects (models, key function signatures, DB schema changes, etc.)
- A summary of what tests will be written or updated: list every test by name. If a test from
  an earlier plan is being deliberately removed or replaced, call it out explicitly with the
  reason. Do NOT silently drop planned tests when writing implementation detail.
- Which documentation files need updates and what sections are affected

When the plan includes visual styling details (backgrounds, borders, colors, padding, font
sizes), mark each one as **required** or **optional**. Required items must appear in the impl
detail plan as concrete steps; optional items must be labelled so the verifier can tell
intentional omissions from accidents.

### Skill authoring conventions

When the plan includes skill definitions (SKILL.md files) that reference other skills in their
instructions or error messages, always use the fully qualified `/plugin:skill` name, not the
bare `/skill` name. Example: `/plan-impl:handoff`, not `/handoff`.

When a skill passes `$ARGUMENTS` (or any user-supplied value) to a shell command, it must tell
Claude to single-quote each argument. Unquoted, the shell expands globs and splits words before
the command sees them.

### Step 4: Cross check

Do an adversarial cross check using any Red Flags or Cross-Check checklists in PHILOSOPHY.md.
For each item that applies to the proposed design, call it out explicitly in the plan with a
note on how to mitigate or address it. End the plan with an **Open questions** section for
anything only the user can decide, each with your recommendation.

### Step 5: Gate

Read `${CLAUDE_PLUGIN_ROOT}/skills/shared/REVIEW.md` and run its **Gate** with:
- stage: "high-level plan"
- slug: the plan's slug
- files: the high-level plan
- next: "write the implementation-detail plan"
- on_approve: "set Status to approved, then invoke `plan-impl:implement` with the Skill tool,
  argument `<slug>`"

Ask the plan's Open questions as extra `:::question` blocks in the same message (inbox) or in
chat (annotate). Do NOT write implementation detail until the gate is approved.
