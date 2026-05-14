# Handoff / Pickup Skills: Implementation Detail

Corresponds to: `2026-05-14-1626-handoff-pickup-skills-high-level.md`

---

## § Implementation Detail

### Step 1 — Create `skills/handoff/SKILL.md`

Create the file at `/Users/eoin/workspace/plan-impl-skills/skills/handoff/SKILL.md` with the following exact content:

```markdown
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

Check whether a `_plans/` directory exists in the current directory. If it does, list its contents (`ls _plans/`) and note the most recent plan file. Do not read it unless the user's context references it.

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
```

---

### Step 2 — Create `skills/pickup/SKILL.md`

Create the file at `/Users/eoin/workspace/plan-impl-skills/skills/pickup/SKILL.md` with the following exact content:

```markdown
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
```

---

### Step 3 — Update `README.md`

#### 3a. Skills table

Add two rows to the existing Skills table (after the `verify` row):

```markdown
| handoff | `/plan-impl:handoff <project> [context]` | Yes | Creates a handoff document in `~/.handoff/<project>/` from free-form context or a plan file |
| pickup | `/plan-impl:pickup [project]` | Yes | Loads the most recent handoff document for a project into the current session |
```

#### 3b. Workflow section

After the existing 5-step workflow list, add:

```markdown
### Cross-session handoff

To continue work in a new session or a different project directory:

1. `/plan-impl:handoff <project> <context>` — Claude synthesizes a handoff document from your context (free-form text or a plan file path) and writes it to `~/.handoff/<project>/`.
2. In the new session: `/plan-impl:pickup <project>` — Claude loads the most recent handoff doc and summarizes what to do next.
```

#### 3c. New section: `~/.handoff/ store`

Add a new top-level section after "The `_plans/` directory" section:

```markdown
## The `~/.handoff/` store

The `handoff` and `pickup` skills use a shared directory at `~/.handoff/` to pass context between sessions and projects.

### Directory structure

```
~/.handoff/
  <project>/
    YYYY-MM-DD-HHmm-<slug>-handoff.md   ← most recent is used by /pickup
    YYYY-MM-DD-HHmm-<slug>-handoff.md
    ...
```

Each handoff document contains: Goal, Current state, Next steps, Key files, Open questions, and optional Context snippets.

### Browsing and managing handoffs

```bash
# List all projects with handoffs
ls ~/.handoff/

# List handoffs for a specific project
ls ~/.handoff/my-project/

# View the most recent handoff
ls ~/.handoff/my-project/ | sort | tail -1 | xargs -I{} cat ~/.handoff/my-project/{}

# Delete all handoffs for a project
rm -rf ~/.handoff/my-project/
```

### Known limitation: basename collisions

When `/pickup` is run without an argument it uses the current directory's basename as the project name. Two unrelated repos with the same basename (e.g., `src`) will share a handoff store. Avoid this by always passing an explicit project name.
```

---

### Step 4 — Cross-check

**High-level vs. impl consistency check:**

| High-level plan item | Impl plan coverage | Status |
|---|---|---|
| `skills/handoff/SKILL.md` new file | Step 1 | Covered |
| `skills/pickup/SKILL.md` new file | Step 2 | Covered |
| Filename format `YYYY-MM-DD-HHmm-<slug>-handoff.md` | Steps 1.4, 1.6 | Covered |
| `pickup` derives project from `basename $PWD` when no arg | Step 2.1 | Covered |
| `pickup` handles missing dir and empty dir explicitly | Steps 2.2, 2.3 | Covered |
| `handoff` handles missing file path gracefully | Step 1.2 | Covered |
| README Skills table update | Step 3a | Covered |
| README Workflow section update | Step 3b | Covered |
| README `~/.handoff/` store section | Step 3c | Covered |
| marketplace.json -- high-level plan noted "if present" | Not needed: marketplace.json registers the plugin, skills auto-discovered from `skills/` | N/A |
| basename collision warning in README | Step 3c "Known limitation" | Covered |

One ambiguity resolved: the high-level plan listed `marketplace.json` as a potential change. On inspection, the file only registers the plugin as a whole; individual skills are auto-discovered from the `skills/` directory structure. No update needed.

---

### Manual verification steps

Execute these after implementation in order:

1. **handoff with free-form text**
   ```
   /plan-impl:handoff test-project "we are building a login page with JWT, next step is to wire up the refresh token endpoint"
   ```
   Verify: file written to `~/.handoff/test-project/`, filename contains timestamp + slug + `-handoff.md`, all six schema sections present and non-empty.

2. **handoff with plan file**
   ```
   /plan-impl:handoff test-project _plans/2026-05-14-1626-handoff-pickup-skills-high-level.md
   ```
   Verify: plan content summarized into handoff doc, Goal and Current state reflect the plan's intent.

3. **pickup with explicit project**
   ```
   /plan-impl:pickup test-project
   ```
   Verify: most recent handoff doc is loaded, Next steps section surfaced, "Ready to continue?" prompt shown.

4. **pickup with no argument** (run from `plan-impl-skills/` directory)
   ```
   /plan-impl:pickup
   ```
   Verify: uses `plan-impl-skills` as project name, loads from `~/.handoff/plan-impl-skills/` (may be empty -- verify correct error message).

5. **pickup missing project**
   ```
   /plan-impl:pickup nonexistent-project-xyz
   ```
   Verify: clear error message, no crash, suggests the `/handoff` command.

6. **handoff with bad file path**
   ```
   /plan-impl:handoff test-project /nonexistent/path/to/file.md
   ```
   Verify: warning shown, falls back to treating path as free-form text, doc still written.
