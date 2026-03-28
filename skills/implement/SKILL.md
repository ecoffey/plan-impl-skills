---
name: implement
description: >
  Create an implementation detail plan from an approved high-level plan, or
  execute an approved implementation detail plan using TDD.
disable-model-invocation: true
argument-hint: [path to plan file]
---

## Instructions

Determine the current phase by reading the most recent plan in `_plans/`
(or the file at $ARGUMENTS if provided).

### Phase A — High-level plan approved, no implementation detail yet

Create a new file at `_plans/YYYY-MM-DD-HHmm-<slug>-impl.md` with a
**§ Implementation Detail** section containing:
- Exhaustive step-by-step instructions
- Every file touched with exact code snippets
- Test cases to add, remove, or update
- Documentation updates: for each affected doc file (README, DESIGN,
  ARCHITECTURE, CHANGELOG, about pages, etc.), list the specific sections
  to add, remove, or revise, with draft content or clear descriptions of
  the changes
- Code comment updates

Must be specific enough to execute without asking questions.

**STOP.** Tell the user the implementation detail is ready for review.
Do NOT proceed until the user gives an unambiguous go-ahead.

### Phase B — Implementation detail approved

Execute the plan following TDD:

1. **Red** — write a failing test that captures the desired behaviour before
   touching production code.
2. **Green** — write the minimal production code that makes the test pass.
3. **Refactor** — clean up duplication and awkward structure while keeping
   tests green.

Never write production code speculatively without a test that exercises it.
Prefer black-box integration tests over heavily mocked unit tests.

Run tests and validate frequently during implementation — do not wait until
the end.

After implementation, review your changes to verify they align with both the
high-level plan and implementation detail, and that documentation updates
happened appropriately.

Do **NOT** run `git add` or `git commit` unless the user explicitly asks.
