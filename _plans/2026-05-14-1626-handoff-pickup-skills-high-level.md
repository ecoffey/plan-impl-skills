# Handoff / Pickup Skills: High-Level Plan

## Starting Prompt

we're going to crreate two new skills. The idea is to share targed context between projects.

1.) `/handoff <project> <context>`: Given the context which might be free form text, or a link to a plan file, create a "hand off document" in ~/.handoff/<project>. This document should be sufficient for another claude session to pick up and run with.

2.) `/pickup <project>`: Find the most recent handoff doc in ~/.handoff/<project>. If <project> is not specified use the current working directory.

---

## § High-Level Plan

### Overview

Two new skills live in this plugin:

| Skill | Invocation | Purpose |
|-------|------------|---------|
| `handoff` | `/handoff <project> [context]` | Synthesize a handoff document from free-form text or a plan file and write it to `~/.handoff/<project>/` |
| `pickup` | `/pickup [project]` | Find the most recent handoff doc for a project and load it as working context |

The skills are standalone: they do not depend on the plan/implement/verify workflow, though they compose well with it (a plan file is a natural handoff input).

---

### File layout

```
skills/
  handoff/
    SKILL.md
  pickup/
    SKILL.md
```

Handoff documents are written to:

```
~/.handoff/<project>/YYYY-MM-DD-HHmm-<slug>-handoff.md
```

The timestamp prefix keeps docs sortable; the slug is a short kebab-case summary of the handoff's intent (e.g., `2026-05-14-1630-jwt-auth-refactor-handoff.md`). `pickup` selects the lexicographically last file in the directory.

---

### Data flow

#### `/handoff`

```mermaid
flowchart TD
    A[User: /handoff project context] --> B{Context type?}
    B -- free-form text --> C[Synthesize handoff doc from text + cwd state]
    B -- path to plan file --> D[Read plan file, extract intent + status]
    C --> E[Write ~/.handoff/project/YYYY-MM-DD-HHmm-slug-handoff.md]
    D --> E
    E --> F[Confirm path to user]
```

#### `/pickup`

```mermaid
flowchart TD
    A[User: /pickup project?] --> B{project arg provided?}
    B -- yes --> C[ls ~/.handoff/project/]
    B -- no --> D[Derive project name from cwd basename]
    D --> C
    C --> E[Select last file lexicographically]
    E --> F[Read and present handoff doc as working context]
    F --> G[Offer to continue where it left off]
```

---

### Handoff document schema

Each handoff doc is a markdown file with the following sections. Claude synthesizes these from the provided context; the schema is enforced by the skill instructions, not a hard type.

```markdown
# Handoff: <project>
Generated: <ISO timestamp>
Source: <free-form | path/to/plan.md>

## Goal
One paragraph: what is this project trying to accomplish and why.

## Current state
What has been done. Key decisions made. Files changed or created.

## Next steps
Ordered list of what the receiving session should do first.

## Key files
Paths and one-line descriptions of the most important files.

## Open questions / blockers
Anything unresolved that the next session needs to address.

## Context snippets
Optional: short code or config excerpts the next session will need immediately.
```

---

### Skill definitions

#### `handoff` SKILL.md (key fields)

```yaml
name: handoff
description: >
  Create a handoff document for a project so another Claude session can pick up
  where this one left off. Accepts free-form context or a path to a plan file.
argument-hint: "<project-name> [context or path-to-plan]"
allowed-tools:
  - Read
  - Write
  - Bash(mkdir:*)
  - Bash(ls:*)
  - Bash(date:*)
```

Instructions summary:
1. Parse `<project>` as the first word of ARGUMENTS; everything after is `<context>`.
2. If `<context>` looks like a file path and the file exists, read it; otherwise treat it as free-form text.
3. Gather supplementary context: current working directory, any `_plans/` files present.
4. Synthesize a handoff doc using the schema above.
5. `mkdir -p ~/.handoff/<project>` and write the file as `~/.handoff/<project>/YYYY-MM-DD-HHmm-<slug>-handoff.md`, where the slug is a short kebab-case summary of the handoff's intent derived from the context.
6. Print the absolute path of the written file.

#### `pickup` SKILL.md (key fields)

```yaml
name: pickup
description: >
  Load the most recent handoff document for a project into the current session.
  If no project is specified, uses the current working directory name.
argument-hint: "[project-name]"
allowed-tools:
  - Read
  - Bash(ls:*)
  - Bash(basename:*)
```

Instructions summary:
1. If ARGUMENTS is empty, derive project name from `basename $PWD`.
2. List `~/.handoff/<project>/` and select the last file (sort is lexicographic; timestamp prefix guarantees chronological order).
3. If the directory or file does not exist, report clearly and stop.
4. Read the file and present it to the user as active working context.
5. Summarize the "Next steps" section and ask: "Ready to continue?"

---

### Which modules change

| Path | Change |
|------|--------|
| `skills/handoff/SKILL.md` | New file |
| `skills/pickup/SKILL.md` | New file |
| `README.md` | Add two rows to the Skills table; add section describing `~/.handoff/` store |
| `marketplace.json` (if present) | Register the two new skills |

No existing skills are modified.

---

### Tests

There is no automated test harness in this repo. Verification is manual:

1. **handoff with free-form text**: run `/handoff my-project "working on auth refactor, need to add JWT support next"` -- confirm file written to `~/.handoff/my-project/`, confirm all schema sections present.
2. **handoff with plan file**: run `/handoff my-project _plans/2026-05-14-1626-handoff-pickup-skills-high-level.md` -- confirm plan content is summarized into the handoff doc.
3. **pickup with explicit project**: run `/pickup my-project` -- confirm most recent doc is loaded and next steps surfaced.
4. **pickup with no arg**: run `/pickup` from a directory named `plan-impl-skills` -- confirm it reads from `~/.handoff/plan-impl-skills/`.
5. **pickup missing project**: run `/pickup nonexistent` -- confirm a clear error message, no crash.

---

### Documentation updates

| File | Section | Change |
|------|---------|--------|
| `README.md` | Skills table | Add `handoff` and `pickup` rows |
| `README.md` | Workflow section | Add note on cross-session/cross-project context sharing |
| `README.md` | New section: `~/.handoff/ store` | Explain the directory structure, format, and how to browse or delete old handoffs |

---

## § Cross-Check

### Red Flags

| Red Flag | Assessment |
|----------|------------|
| **Information Leakage** | The handoff doc schema is defined only in the `handoff` skill. `pickup` reads whatever it finds -- it does not re-encode the schema. No leakage. |
| **Temporal Decomposition** | Skills are structured around user intent (create vs. consume) not around file I/O steps. Clean. |
| **Pass-Through Method** | `pickup` is thin by design: find file, read it, present it. This is appropriate -- there is no hidden complexity being deferred. |
| **Punting Complexity** | **Mild flag:** `pickup` with no handoff docs present must report clearly rather than producing a confusing empty-state. Mitigation: explicit check and user-friendly message in the instructions. |
| **Shallow Module** | Both skills are genuinely thin. `handoff` earns its keep by synthesizing structured output from messy input. `pickup` earns its keep by eliminating the need to remember where docs live and selecting the right one automatically. Acceptable. |
| **Hard to Name** | Names are crisp and domain-obvious. No flag. |

### High-Level Cross Checks

| Check | Assessment |
|-------|------------|
| **Correctness** | No existing skills are touched; no invariants at risk. The only correctness concern is argument parsing (project name vs. context). Mitigation: instructions specify "first word is project, rest is context", which is deterministic. |
| **Performance** | File I/O only. `ls` on `~/.handoff/<project>/` is O(n) in handoff count -- negligible. |
| **Data Integrity** | Handoff docs are append-only (new file per handoff). No existing files are ever overwritten. Old handoffs remain accessible. |

### Additional concern: project name collisions

Two different repos could share the same directory basename (e.g., `src`). `pickup` with no argument uses `basename $PWD`. Mitigation: users can always pass an explicit project name. This is a known limitation worth documenting in the README.

---

### Feedback Log

**Comment on filename format** (after `~/.handoff/<project>/YYYY-MM-DD-HHmm-handoff.md`):
> lets also include a descriptive slug in the filename

Incorporated: filename format updated to `YYYY-MM-DD-HHmm-<slug>-handoff.md` throughout. The slug is derived by Claude from the handoff context, e.g., `2026-05-14-1630-jwt-auth-refactor-handoff.md`.
