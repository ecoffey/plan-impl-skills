---
name: implement
description: >
  Write the implementation-detail plan for an approved high-level plan, or execute an
  approved implementation-detail plan using TDD. Invoke only when the high-level plan's
  Status line records approval (approved or impl-approved), or when the user runs it.
argument-hint: "[plan slug or path to a plan file]"
allowed-tools:
  - Bash(bash ${CLAUDE_PLUGIN_ROOT}/skills/scripts/plan-impl-config.sh:*)
  - Bash(date:*)
  - Bash(shasum:*)
  - Bash(bash ${CLAUDE_PLUGIN_ROOT}/skills/scripts/find-plan.sh:*)
  - mcp__plannotator__plannotator
  - mcp__plannotator__plannotator_inbox
---

## Configuration

!`bash ${CLAUDE_PLUGIN_ROOT}/skills/scripts/plan-impl-config.sh`

Current UTC time: !`date -u +%Y-%m-%d-%H%M`

Plan: !`bash ${CLAUDE_PLUGIN_ROOT}/skills/scripts/find-plan.sh $ARGUMENTS`

If any line above is not command output, run those commands yourself. Use these values
everywhere below. Mention any `warning=` lines to the user once.

## Instructions

### Step 0: Load references and determine the phase

Read the files at `reference.PHILOSOPHY.md`, `reference.IMPLEMENTATION_STRATEGY.md` and
`reference.TESTING_STRATEGY.md`. Use PHILOSOPHY.md (including its Red Flags) to guide design
decisions; follow IMPLEMENTATION_STRATEGY.md and TESTING_STRATEGY.md in Phase B.

Read `high_level` (and `impl` if set). Choose the phase from the high-level plan's `Status:`:

| Status | Phase |
|---|---|
| `approved` | A |
| `impl-approved` | B |
| `draft` or `detailed` | Stop: tell the user the plan is waiting on its gate, and link the Inbox thread if there is one |
| `implemented` or `verified` | Stop: tell the user it is done; offer `/plan-impl:verify` |
| missing (legacy plan) | A if `impl` is empty, else B, after the user confirms |

If `high_level` is empty, stop and tell the user no plan was found in `plans_dir`.

### Phase A: write the implementation detail

Create `<plans_dir>/<UTC time>-<slug>-impl.md` with a **§ Implementation Detail** section
containing:
- Exhaustive step-by-step instructions
- Every file touched with exact code snippets
- Test cases to add, remove, or update
- Documentation updates: for each affected doc file (README, DESIGN, ARCHITECTURE, CHANGELOG,
  about pages, etc.), list the specific sections to add, remove, or revise, with draft content
  or clear descriptions of the changes
- Code comment updates

Must be specific enough to execute without asking questions.

**CLI and external tool flags:** When the plan references specific CLI flags or output formats
for external tools (e.g. `--json`, `--format`, subcommand names), verify them against `--help`
before writing code that depends on them. Do not assume flag names or output shapes from
documentation or prior knowledge: run the tool and check. Record verified shapes in the plan as
notes (e.g. "verified: `qmd search --json` returns `file`, `title`, `snippet`, `score`") so
Phase B does not re-discover them. Do the same for an external tool's retry and idempotency
rules (what happens when the same request is sent twice, or resent with changes) before the plan
relies on retrying or resending.

**Cross check:** Re-read the high-level plan and the implementation plan you just wrote and make
sure they are consistent. Be thorough. Fix any issues in the implementation plan and list them
for the user. If there is ambiguity, add it to an Open questions section.

If any step adds, removes, or reorders a field or parameter on an existing type (struct, data
class, record, etc.), grep for *every* call site that constructs that type positionally, across
the whole repo, and confirm each one still binds correctly. A field inserted in the middle of a
parameter list is the highest-risk case: a positional call written before the change can
silently rebind an existing argument onto the new parameter instead of failing to compile, if
the two types happen to unify. List the grep and its result in the impl plan.

Set the high-level plan's `Status:` to `detailed`, then read
`${CLAUDE_PLUGIN_ROOT}/skills/shared/REVIEW.md` and run its **Gate** with:
- stage: "implementation detail"
- slug, files: the high-level plan and the impl plan
- next: "implement the plan with TDD"
- on_approve: "set Status to impl-approved, then invoke `plan-impl:implement` with the Skill
  tool, argument `<slug>`"

Do NOT start Phase B until the gate is approved.

### Phase B: execute

Execute the impl plan following IMPLEMENTATION_STRATEGY.md and TESTING_STRATEGY.md.

Do **NOT** run `git add` or `git commit` unless the user explicitly asks.

When the implementation is finished:
1. Set `Status:` to `implemented`.
2. Invoke the `plan-impl:verify` skill with the Skill tool, passing the slug. Its Report is
   the "implementation done" message: verify opens it with what was implemented, so there is no
   separate report.
