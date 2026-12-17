---
name: pickup
description: >
  Load the most recent handoff document for a project into the current session.
  Use when the user says "pick up", "pickup", "load handoff", "continue from
  handoff", or "what was I working on in <project>".
argument-hint: "[--project <name>]"
allowed-tools:
  - Read
  - Bash(ls:*)
  - Bash(bash ${CLAUDE_PLUGIN_ROOT}/skills/scripts/plan-impl-config.sh:*)
---

## Configuration

!`bash ${CLAUDE_PLUGIN_ROOT}/skills/scripts/plan-impl-config.sh`

If the block above is not command output, run that command yourself.

## Instructions

### Step 1: Find the handoff store

Arguments: `$ARGUMENTS`

- `--project <name>` (or a bare `<name>`): the store is `~/.handoff/<name>/`.
- No arguments: the store is `~/.handoff/<project_key>/`. If that store does not exist or holds
  no `*-handoff.md` files, fall back to the legacy store `~/.handoff/<basename of repo_root>/`
  and tell the user you used it.

If no store exists, stop and tell the user: "No handoff found for this project. Create one with
`/plan-impl:handoff`."

### Step 2: Select the most recent handoff doc

List the store and select the lexicographically last `*-handoff.md` (the timestamp prefix makes
it the most recent). If there is none, stop and tell the user the store is empty.

### Step 3: Read and present it

Read the file. Present it in full, then a brief summary:
- the **Goal** in one sentence
- the **Next steps** list verbatim

If its `Repo:` line names a different directory than `repo_root`, say so: the user may want to
continue there instead.

### Step 4: Offer to continue

Ask: "Ready to continue? If yes, I'll start on step 1 of the next steps above."

Do not begin any implementation work until the user confirms.
