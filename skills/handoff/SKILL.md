---
name: handoff
description: >
  Create a handoff document for a project so another Claude session can pick up
  where this one left off. Accepts free-form context or a path to a plan file.
  Use when the user says "hand off", "handoff", "create a handoff", or "I want
  to continue this in another session".
argument-hint: "<project-name> [context or path-to-plan]"
allowed-tools:
  - Read
  - Write
  - Bash(mkdir -p:*)
  - Bash(ls:*)
  - Bash(date:*)
  - Bash(pwd:*)
  - Bash(bash ~/.claude/plugins/marketplaces/plan-impl-skills/skills/scripts/find-plans-dir.sh:*)
---

## Instructions

### Step 1 — Parse arguments

Split `$ARGUMENTS` on the first space:
- First token = `<project>` (the name of the handoff store directory)
- Everything after the first space = `<context>`

If `$ARGUMENTS` is empty, stop and ask: "Please provide a project name. Usage: `/handoff <project> [context or plan-file-path]`"

### Step 2 — Determine context source

Check whether `<context>` looks like a file path (starts with `/`, `~`, `./`, or `../`, or ends with `.md`):
- If it looks like a path and the file exists: read the file. Use its contents as the primary source.
- If it looks like a path but the file does not exist: warn the user ("Could not find file: <path>") and fall back to treating it as free-form text.
- Otherwise: treat `<context>` as free-form text.

### Step 3 — Gather supplementary context

Run `pwd` to get the current working directory. Note the directory name — it may inform the handoff if context is sparse.

Run `bash ~/.claude/plugins/marketplaces/plan-impl-skills/skills/scripts/find-plans-dir.sh` to get the resolved plans directory. Check whether it exists. If it does, list its contents (`ls <resolved-plans-dir>`) and note the most recent plan file. Do not read it unless the user's context references it.

### Step 4 — Derive the slug

From the context (whether file-based or free-form), derive a short 2-5 word kebab-case slug that captures the intent of this handoff. Examples:
- "working on JWT auth refactor" → `jwt-auth-refactor`
- A plan file titled "Handoff / Pickup Skills" → `handoff-pickup-skills`
- "fixing the login bug" → `login-bug-fix`

### Step 5 — Synthesize the handoff document

Write a handoff document using this exact schema:

```markdown
# Handoff: <project>
Generated: <ISO 8601 timestamp, e.g. 2026-05-14T16:45:00Z>
Source: <"free-form text" | "path/to/file.md">

## Goal
One paragraph: what is this project trying to accomplish and why.
Be specific enough that a reader with no prior context understands
the objective and the motivation.

## Current state
What has been done. Key decisions made and why. Files changed or created.
If context is sparse, note that this section is based on limited information.

## Next steps
Ordered list of concrete actions the receiving session should take first.
Each item should be specific enough to act on without ambiguity.

## Key files
Paths and one-line descriptions of the most important files.
Include any plan files, config files, or source files central to the work.

## Open questions / blockers
Anything unresolved that the next session needs to address.
If none, write "None identified."

## Context snippets
Short code, config, or command excerpts the next session will need immediately.
Omit if nothing specific is needed.
```

Fill every section. Do not omit sections even if brief. If information is unavailable for a section, say so explicitly rather than leaving it empty.

### Step 6 — Write the file

Run: `mkdir -p ~/.handoff/<project>`

Write the handoff document to:
`~/.handoff/<project>/YYYY-MM-DD-HHmm-<slug>-handoff.md`

Use the current UTC time for the timestamp (run `date -u +"%Y-%m-%d-%H%M"` to get it).

### Step 7 — Confirm

Print the absolute path of the written file and a one-sentence summary of what was captured.
