---
name: process-feedback
description: >
  Process inline feedback comments on a plan file. Use proactively when the
  user says they left comments, left feedback, added inline comments, or
  asks you to check their comments on a plan.
argument-hint: "[path to plan file]"
allowed-tools:
  - Bash(bash ~/.claude/plugins/marketplaces/plan-impl-skills/skills/scripts/find-reference.sh:*)
  - Bash(bash ~/.claude/plugins/marketplaces/plan-impl-skills/skills/scripts/find-plans-dir.sh:*)
---

## Instructions

### Step 0 — Load design philosophy

Run `bash ~/.claude/plugins/marketplaces/plan-impl-skills/skills/scripts/find-reference.sh PHILOSOPHY.md` to get the resolved path, then read that file.

Note which location resolved. You will use it in the "Identify reusable feedback" stage.

Run `bash ~/.claude/plugins/marketplaces/plan-impl-skills/skills/scripts/find-plans-dir.sh` to get the resolved plans directory (referred to as `<plans-dir>` below).

Read the plan file at $ARGUMENTS, or if no argument is given, find the most
recently modified file in `<plans-dir>` (filenames use UTC timestamp format
`YYYY-MM-DD-HHmm`).

### Stage the file before editing

Before making any edits, stage the file:

```bash
git add "$PLAN_FILE"
```

This ensures your edits will show up as a diff against the staged version, making it easy for the user to review changes.

### Process inline comments

Look for inline comments — text inserted by the user such as
`^^ do this instead ^^` or similar editorial markers.

For each inline comment found:
1. Incorporate the requested change into the document.
2. Remove the inline comment from where it appears.
3. Move the comment verbatim to the end of the document under a
   `### Feedback Log` section. Include enough surrounding context so the
   comment's intent is clear on its own.

Keep the Feedback Log in chronological order — do not rearrange entries.

### Identify reusable feedback

After processing all inline comments, review the feedback holistically. For each piece of feedback, ask: **could this apply again in a future task, or only to this specific plan?**

If feedback is generic/reusable, suggest (but do not automatically make) the appropriate update:

| Feedback type | Suggested destination |
|---|---|
| How I should approach planning or execution | The `plan` or `implement` skill in `~/.claude/skills/` |
| General coding style, conventions, or workflow preferences | `~/CLAUDE.md` (global preferences) |
| Project-specific conventions or constraints | `AGENTS.md` in the project root |
| Non-obvious project context or decisions | Project memory in `.claude/memory/` |
| Design principle or complexity heuristic | The philosophy file resolved in Step 0; if that was the plugin default (inside `~/.claude/plugins/marketplaces/plan-impl-skills/`), suggest `philosophy/` in the project root or `~/.plan-impl/philosophy/` depending on whether it should apply project-wide or globally |

Present these suggestions clearly so the user can decide what to persist.

### Stop and wait

**STOP.** Tell the user:
1. The feedback has been incorporated and the updated plan is ready for review.
2. Any suggestions for persisting generic feedback to the appropriate location.

Do NOT proceed until the user gives an unambiguous go-ahead.
