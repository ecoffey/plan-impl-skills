# plan-impl review protocol

Every plan-impl skill hands work to the person through the three operations below. Skills say
which operation, with which inputs, and what should happen next; only this file knows how
Plannotator is called.

The `review` value comes from the skill's Configuration block: `inbox` (default) or `annotate`.

Plan state lives in the high-level plan's `Status:` line (the line under its title):

```
draft -> approved -> detailed -> impl-approved -> implemented -> verified
```

A plan without a `Status:` line is a legacy plan: infer its stage from which files exist.

## Gate: stop until the person approves

Inputs:
- **stage** (for example "high-level plan")
- **slug**
- **files** (absolute paths)
- **next**: what approval unlocks, one sentence
- **on_approve**: exactly what to do once approved (for example "set Status to approved, then
  invoke `plan-impl:implement` with the Skill tool, argument `<slug>`")

### review=inbox

1. Load the `plannotator_inbox` tool with ToolSearch (`+plannotator inbox`) if it is not loaded.
2. Compute the content key: run `shasum <files> | shasum` and take the first 12 characters. Re-sending unchanged files
   (a retry) reuses the key and cannot post twice; revised files get a new key.
3. If this thread already has an open question from an earlier gate for this stage (a revision
   round), find it: `read_thread` with no id lists your threads; read the one named `<slug>`.
   Send the new gate with `reply_to` set to the newest message in that thread and `supersedes`
   naming the old open question(s), so only one "Approve?" is live.
4. Call it with `action: send_message`:
   - `thread`: the slug (ignored when `reply_to` is set)
   - `subject`: `<slug>: <stage> ready for review`
   - `attachments`: the files
   - `idempotency_key`: `<slug>-<stage>-<content key>`
   - `body`: two or three lines on what changed since the last gate (or what the plan covers, on the
     first gate), a link to each file, the line `On approval: <on_approve>`, then:

     ```
     :::question
     Approve the <stage>?

     Approving lets me <next>. Comments on the attached files come back with your answer.

     - [ ] Approve
     - [ ] Revise per my comments

     Recommended: <your honest pick>
     Stopped: waiting for <stage> approval
     Stakes: <next>
     :::
     ```
5. End your turn. The reply arrives in this session by itself; do not wait or poll.

Never answer a gate question yourself with a `Decided:` reply, even when the Inbox suggests it:
approval is the person's sign-off.

### review=annotate

Call the `plannotator` tool with `action: annotate`, `target: <files>`, `gate: true`. End your turn.

### When the Inbox cannot be used

Fall back to the annotate form for this run, and say so in one line, only when the
`plannotator_inbox` tool is missing or its result says the Inbox is off (it stays off until the
person first runs `plannotator inbox` themselves). Never turn the Inbox on for them.

Any other error (a refused key, a bad field): do not switch surfaces and do not retry blindly.
Show the person the error and fix the call.

## Report: hand over results without stopping

Inputs:
- **kind** (for example "verify findings")
- **thread**: the slug, so the plan, its gates and its reports share one thread; or a thread name
  the skill gives
- **summary**
- **files**
- optional **decisions**: choices only the person can make, numbered to match the attached file
- **on_answer** (required with decisions): exactly what to do with the picks (for example "fix
  the picked findings in `<file>`, then set Status to verified")

- **review=inbox:** `send_message` with `thread`, the summary as the body, `attachments`,
  `idempotency_key` `<thread>-<kind>-<content key>` (computed as in Gate), and, if there are
  decisions, the line `On answer: <on_answer>` followed by a `:::question-multi` block with
  `Recommended:`, `Holds up:` and `Stakes:` lines. Then end your turn or go on with work that does
  not depend on the answer.
- **review=annotate:** give the summary in chat, then open the main file with the `plannotator`
  tool, `action: annotate`, no gate. Ask any decisions in chat.
- Inbox unavailable: as for Gate.

## Reply: when an answer comes back

This applies to Plannotator annotate feedback and to Inbox replies on a plan-impl thread. Work
from the files and the thread, not from memory: the conversation may have been compacted since
the message was sent.

1. **Find what is being answered.** For an Inbox reply, `read_thread` its thread and find the
   message holding the answered question: its `On approval:` or `On answer:` line says what to do
   and its attachments are the files. For annotate feedback, the session names the file; use the
   `on_approve` or `on_answer` you set when you opened it.
2. **Comments on files.** For each comment: make the change in that file, then append the comment
   verbatim, with enough surrounding context to stand on its own, to a `### Feedback Log`
   section at the end of that file. Keep the log chronological; date each entry and name its
   source (Inbox thread or Plannotator session id).
3. **Lessons.** Look at the feedback as a whole and ask, for each piece: could this apply to future
   work, or only to this plan? For reusable lessons, suggest (never make) an update:

   | Lesson type | Destination |
   |---|---|
   | How plans are written or executed | The plan-impl plugin's own skill files (`skills/<name>/SKILL.md` in the plugin repo) |
   | Personal style or workflow preferences | `~/.claude/CLAUDE.md` |
   | Project conventions or constraints | The project's `CLAUDE.md` or `AGENTS.md` |
   | Non-obvious project context | Auto-memory, `~/.claude/projects/<project>/memory/` |
   | A design, implementation or testing principle | The matching doc under `references_dir`; if `references_dir` is unset, suggest setting it and copying the plugin default there first |

4. **Act on the answer.**
   - **Gate, Approve with no comments:** follow its `On approval:` line.
   - **Gate, comments or "Revise":** run the same Gate again with the revised files (step 3 of
     Gate supersedes the old question).
   - **Report decisions:** re-read the attached file, then follow its `On answer:` line for exactly
     the picked items.
   - **An answer that asks something back or thinks out loud** is not a pick: reply in the same
     thread (`reply_to` the reply's id) and wait for a clear answer.
