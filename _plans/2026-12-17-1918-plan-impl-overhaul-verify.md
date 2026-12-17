# Verify: plan-impl overhaul

Plans: `2026-12-17-1852-plan-impl-overhaul-high-level.md`, `2026-12-17-1909-plan-impl-overhaul-impl.md`.
Reviewer: a fresh general-purpose subagent. Finding 1 was re-checked by hand against `plannotator inbox --help` (line 115).

Summary: all 16 files in the impl plan match the working tree byte for byte; old scripts and process-feedback are deleted; the suites pass (10 + 26 + 13). Nearly every finding is a defect in the plans themselves, not drift from them.

## Deviations

1. `skills/implement/SKILL.md:93-95`: the high-level plan says Phase B ends with verify, **then a Report "implementation done"**. The skill stops after invoking verify, and the impl plan doesn't list this as a deviation.
2. `skills/handoff/SKILL.md:35`: the high-level plan says to parse with `$ARGUMENTS[0]` and the rest. It still uses prose parsing. That's defensible because `--project` is a flag, but it isn't recorded.

## Omissions

3. Steps 11.3 and 11.4 have not been run: the interactive smoke test (an Inbox round trip, annotate mode, philosophize, handoff and pickup) and `claude plugin update` after a push. Status says `implemented`, but the skills haven't run end to end in a real session.

## Additions

None.

## Red Flags

4. **Information Leakage (minor):** `skills/shared/REVIEW.md:96` hardcodes "invoke `plan-impl:implement`" in Reply handling instead of using the Gate's `next` input, so the protocol knows the workflow's routing.

## Bugs

5. **Every revision round falls back to annotate** (`REVIEW.md:28`, `REVIEW.md:57`).
   - The key is `idempotency_key: <slug>-<stage>-<Status>`. After "Revise", Status doesn't change, so the revised gate reuses the key with a new body.
   - Plannotator refuses that (verified, `plannotator inbox --help`:115).
   - REVIEW.md treats any error as "Inbox cannot be used", so the run drops to annotate.
   - The re-gate also doesn't `supersedes` the old question, so a stale "Approve?" stays answerable.
   - **Fix:** add a revision counter (or a hash of the files) to the key; reply into the thread and supersede the previous gate question; only fall back to annotate when the tool is missing or the Inbox is off, not on any error.
6. **`philosophize` glob is expanded by the shell** (`skills/philosophize/SKILL.md:30`).
   - `resolve-scope.sh $ARGUMENTS` is run through Bash (zsh), so an unquoted `src/**/*.py` expands before the script sees it.
   - Reproduced: 1 file instead of 2.
   - A pattern with no match fails with `zsh: no matches found`.
   - **Fix:** quote the arguments (`resolve-scope.sh '<scope>' ['<base>']`) and say so in the skill.
7. **Report answers have no handler** (REVIEW.md Reply, lines 74-99).
   - Reply covers gate answers only. It has no case for a `:::question-multi` pick from verify or philosophize.
   - Its "re-read Status" step doesn't apply to `philosophize: <scope>` or `handoff: <slug>` threads.
   - verify's "act when the user picks" relies on conversation memory, which is the compaction risk the plan meant to remove.
   - **Fix:** add a "Report answers" branch that re-reads the attached findings file and acts on the picked numbers.
8. **verify reads REVIEW.md too late** (`skills/verify/SKILL.md:63`): Step 4 uses REVIEW.md's lessons table, but REVIEW.md is first read in Step 5. **Fix:** read it at Step 4.
9. **Config comment stripping is too eager** (`skills/scripts/plan-impl-config.sh:54`): `plans_dir=~/p#1 # c` becomes `~/p`. The rule triggers on ` #` but strips from the first `#`. **Fix:** strip from the first whitespace-then-`#`; add a test. Low severity.
10. **Worktrees and key collisions** (`plan-impl-config.sh:14-16`).
    - A git worktree gets a different `project_key`, so per-project config and handoffs don't follow it. This could key on `git rev-parse --git-common-dir`.
    - `/a/b_c` and `/a_b/c` produce the same key (inherited from the old scheme).
    - Low severity.
11. **Small edge cases** (low):
    - An invalid per-project `review` value defaults to `inbox` instead of falling back to the global setting.
    - `pickup` falls back to the legacy store only when the new store is missing, not when it's empty.

## Checked and fine

- Status transitions across plan, Reply, implement and verify.
- `disable-model-invocation` is removed from implement and set on philosophize.
- No stale references to old scripts or paths.
- The scripts are safe on bash 3.2.

## Reusable lessons (suggestions, not applied)

- **Skill authoring:** any skill that passes `$ARGUMENTS` to a shell command must quote it. Destination: the "Skill authoring conventions" section of `skills/plan/SKILL.md`, next to the fully-qualified-names rule.
- **External APIs:** before relying on a send-and-retry flow, read the external tool's retry and idempotency rules (this is what bit finding 5). Destination: `skills/implement/SKILL.md`, next to the existing "CLI and external tool flags" rule.

## Resolution

You picked every finding except 2 and 3 (2 is recorded, 3 is the pending smoke test), plus both lessons. All are fixed and uncommitted:

- **1:** verify's Report opens with "Implementation done:" when Status is `implemented`. It is the single implementation-done message; implement says so instead of sending a second report.
- **4:** Gate takes an `on_approve` input and Report takes `on_answer`. The calling skill supplies the routing, and the message body carries it as an `On approval:` / `On answer:` line. REVIEW.md no longer names `plan-impl:implement`.
- **5:**
  - The gate key is `<slug>-<stage>-<content hash of the files>`, so a retry reuses its key and a revision gets a new one.
  - Revision gates `reply_to` the thread and `supersedes` the old open question.
  - The fallback to annotate happens only when the tool is missing or the Inbox is off; other errors are shown, not hidden.
- **6:** philosophize single-quotes each argument to `resolve-scope.sh`.
- **7:** REVIEW.md's Reply section first finds the answered message in the thread (its `On approval:` / `On answer:` line and attachments) instead of relying on memory, and has a branch for report decisions.
- **8:** verify reads REVIEW.md in Step 1.
- **9:** only `#` at the start of a line or after whitespace starts a comment. New test: hash inside a value is kept.
- **10:** worktrees key on the main checkout (`git rev-parse --path-format=absolute --git-common-dir`, verified on git 2.38.1). New tests: shared key, shared per-project config, shared `<project>`, relative paths still resolve against the worktree's own root, `repo_root` is the worktree. The `_` collision is documented in the README as a known limitation; fixing it would change the key format and break existing per-project files.
- **11:** an invalid `review` value is rejected in the layer it appears in, so the next layer's value wins (new test). pickup falls back to the legacy store when the new store is missing or empty.
- **Lessons:** plan's authoring conventions now require quoting `$ARGUMENTS` in shell calls; implement's CLI rule now covers retry and idempotency behaviour.

Tests: config 34, find-plan 10, resolve-scope 13, all passing. `claude plugin validate .` passes.

### Feedback Log

- 2026-12-17, Inbox thread plan-impl-overhaul (reply msg_01MA2Q5MAZYTZDMK9QR7X5K2B0): picked 5, 6, 7, 8, 1, 4, 9, 10, 11 and Lessons.
- 2026-12-17, Inbox thread plan-impl-overhaul (reply msg_01MA2R4TC1MXQTJFQPXR3S9000), on "Not fixed: paths like /a/b_c and /a_b/c still share a config key": "lts fix that now, and I'll deal with the breaking changes as i encounter them". Fixed: project keys percent-encode `%` and `_` before mapping `/` to `_`; keys for paths without either are unchanged. New tests: different keys for `/a/b_c` and `/a_b/c`, encoded name, plain name. Config suite: 37 passing. README upgrade note added.
