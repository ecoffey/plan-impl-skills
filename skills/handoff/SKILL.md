---
name: handoff
description: >
  Create a handoff document for a project so another Claude session can pick up
  where this one left off. Accepts free-form context or a path to a plan file.
  Use when the user says "hand off", "handoff", "create a handoff", or "I want
  to continue this in another session".
argument-hint: "[--project <name>] [context or path-to-plan]"
allowed-tools:
  - Read
  - Write
  - Bash(mkdir -p:*)
  - Bash(ls:*)
  - Bash(bash ${CLAUDE_PLUGIN_ROOT}/skills/scripts/plan-impl-config.sh:*)
  - Bash(date:*)
  - Bash(shasum:*)
  - mcp__plannotator__plannotator
  - mcp__plannotator__plannotator_inbox
---

## Configuration

!`bash ${CLAUDE_PLUGIN_ROOT}/skills/scripts/plan-impl-config.sh`

Current UTC time: !`date -u +%Y-%m-%d-%H%M` (ISO: !`date -u +%Y-%m-%dT%H:%M:%SZ`)

If any line above is not command output, run those commands yourself. Use these values
everywhere below. Mention any `warning=` lines to the user once.

## Instructions

### Step 1: Parse arguments

Arguments: `$ARGUMENTS`

- If they start with `--project <name>`, the store is `~/.handoff/<name>/` and the rest is
  `<context>`. Use this to hand off into a different project directory.
- Otherwise the store is `~/.handoff/<project_key>/` and all of the arguments are `<context>`.

`<context>` may be empty: then build the handoff from this conversation.

### Step 2: Determine the context source

Check whether `<context>` looks like a file path (starts with `/`, `~`, `./`, or `../`, or ends
with `.md`):
- If it looks like a path and the file exists: read it and use it as the primary source.
- If it looks like a path but the file does not exist: warn the user ("Could not find file:
  <path>") and treat it as free-form text.
- Otherwise: treat it as free-form text, alongside what you know from this conversation.

### Step 3: Gather supplementary context

List `plans_dir` if it exists and note the most recent plan file. Do not read it unless the
context references it.

### Step 4: Derive the slug

From the context, derive a short 2-5 word kebab-case slug that captures the intent of this
handoff. Examples:
- "working on JWT auth refactor" -> `jwt-auth-refactor`
- A plan file titled "Handoff / Pickup Skills" -> `handoff-pickup-skills`
- "fixing the login bug" -> `login-bug-fix`

### Step 5: Synthesize the handoff document

Write a handoff document using this exact schema:

```markdown
# Handoff: <project name or repo basename>
Generated: <ISO time>
Repo: <repo_root>
Source: <"free-form text" | "conversation" | "path/to/file.md">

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
Absolute paths and one-line descriptions of the most important files.
Include any plan files, config files, or source files central to the work.

## Open questions / blockers
Anything unresolved that the next session needs to address.
If none, write "None identified."

## Context snippets
Short code, config, or command excerpts the next session will need immediately.
Omit if nothing specific is needed.
```

Fill every section. If information is unavailable for a section, say so explicitly rather than
leaving it empty.

### Step 6: Write the file

Run `mkdir -p <store>` and write the document to `<store>/<UTC time>-<slug>-handoff.md`.

### Step 7: Confirm

Print the absolute path of the written file and a one-sentence summary. Then read
`${CLAUDE_PLUGIN_ROOT}/skills/shared/REVIEW.md` and run its **Report** with kind "handoff",
thread `handoff: <slug>`, the handoff file, and that summary plus the pickup command
(`/plan-impl:pickup`, with `--project <name>` if one was given).
