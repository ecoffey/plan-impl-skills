---
name: pickup
description: >
  Load the most recent handoff document for a project into the current session.
  Use when the user says "pick up", "pickup", "load handoff", "continue from
  handoff", or "what was I working on in <project>".
argument-hint: "[project-name]"
allowed-tools:
  - Read
  - Bash(ls:*)
  - Bash(basename:*)
  - Bash(pwd:*)
---

## Instructions

### Step 1 — Determine the project name

If `$ARGUMENTS` is non-empty: use `$ARGUMENTS` as the project name (trim whitespace).

If `$ARGUMENTS` is empty: run `basename $(pwd)` and use the result as the project name. Tell the user: "No project specified — using current directory name: `<name>`."

### Step 2 — Find the handoff directory

Check whether `~/.handoff/<project>/` exists:
- If it does not exist: stop and tell the user "No handoff store found for project '<project>'. Create one with `/handoff <project> <context>`."

### Step 3 — Select the most recent handoff doc

Run `ls ~/.handoff/<project>/` and sort the results. Select the lexicographically last filename (the timestamp prefix guarantees this is the most recent).

If the directory is empty: stop and tell the user "The handoff store for '<project>' exists but contains no documents."

### Step 4 — Read and present the handoff doc

Read the file at `~/.handoff/<project>/<selected-filename>`.

Present it to the user in full, then print a brief summary:
- The **Goal** in one sentence
- The **Next steps** list verbatim

### Step 5 — Offer to continue

Ask: "Ready to continue? If yes, I'll start on step 1 of the next steps above."

Do not begin any implementation work until the user confirms.
