# Implementation Strategy

Execute the plan following TDD:

1. **Red** — write a failing test that captures the desired behaviour before
   touching production code.
2. **Green** — write the minimal production code that makes the test pass.
3. **Refactor** — clean up duplication and awkward structure while keeping
   tests green.

You should go through multiple cycles of red-green-refactor for each component.

Never write production code speculatively without a test that exercises it.

Run tests and validate frequently during implementation — do not wait until
the end.
