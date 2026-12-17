# plan-impl overhaul

Status: verified

## Starting Prompt

Original request:

> its been a while since I've work on this set of skills, and harnesses have improved a lot since then. Do a clsoe and careful audit of the skills and suggest updates, improvements, or removals as need. e.g. does `/handoff` still make sense now that we have SendMessage?
>
> then I want to talk through two things:
>
> 1.) Adding a "philosophize" skill that will "Audit the codebase (or a targeted subset) for dirft from the projects PHILOSOPHY.md and IMPLEMENTATION_STRATEGY.md. Reports deviations and offers to create a plan to bring the code back into alignment". can take an arg hint of "whole codebase", "current diff", "branch vs main", etc.
>
> 2.) The skills already offer to open things in plannotatoar. we should sniff if the Inbox feature is present and if so send things there. This should be configurable.

Follow-up decisions (from Plannotator annotations and chat):

> include TESTING_STRATEGY and push everything to inbox. you can attach the specific plan files to the inbox messages
>
> thinking that maybe we *require* plannotator, and drop this skill [process-feedback] altogether. it was written before i knew about plannotator.
>
> [on find-reference.sh] if we're going to create a config file, maybe we do the same here to say where the default location is for plans? (confirmed: meant reference docs) instead of a combo of skill heuristics and scripts, we just always go look at the config
>
> well "go to inbox" is still an option right? its just everything goes if "inbox" is whats picked in the config, right?

Arguments passed to `/plan-impl:plan` (note: the harness substituted `${CLAUDE_PLUGIN_ROOT}` inside these arguments with the cache path; the intended text is `${CLAUDE_PLUGIN_ROOT}`):

> Overhaul the plan-impl plugin based on the 2026-12-17 audit and decisions:
> 1. Bug fixes: implement's dead RED_FLAGS.md reference and garbled "/verify" step; fully qualified /plan-impl:* names everywhere (handoff, pickup, implement); corrected "persist lessons" destinations (~/.claude/CLAUDE.md, ~/.claude/projects/<p>/memory/, plugin skill files, AGENTS.md ok); real timestamps via dynamic `date -u` injection; one consistent "latest plan" rule (timestamp-prefix sort); replace hardcoded ~/.claude/plugins/marketplaces/... paths with ${CLAUDE_PLUGIN_ROOT}; narrow plan's auto-trigger description; clean up TESTING_STRATEGY.md (numbering; move the HEAD-branch helper rule out of the plugin default); README local-dev via `claude --plugin-dir` and version bump policy.
> 2. Unified config: replace find-plans-dir.sh and find-reference.sh with one resolver reading ~/.plan-impl/config (global) and ~/.plan-impl/projects/<sanitized-repo-root> (per-project), key=value. Keys: plans_dir, references_dir, review (inbox|annotate, default inbox). Backward compat: a per-project file with a single bare line (no '=') means plans_dir; existing ~/.plan-impl/plans-dir migrates. Drop implicit ./philosophy/ discovery. Absolute paths out. Tests for the resolver.
> 3. Plannotator becomes required. Remove process-feedback. With review=inbox, every gate and report goes to the Plannotator Inbox via the plannotator_inbox tool, attaching the plan files, approval as a :::question with Stopped:, one thread per plan slug. With review=annotate, gates open a Plannotator annotate review. If the Inbox is unavailable, say so and fall back to annotate for that run. Shared logic lives in one reference doc, including the "identify reusable feedback/lessons and suggest where to persist" step.
> 4. verify: adversarial reviewer runs as a fresh subagent; main session presents findings and asks.
> 5. handoff/pickup: keep; project arg optional in both, store keyed so basename collisions are avoided.
> 6. New skill /plan-impl:philosophize [diff | branch [base] | whole | <path/glob>]: user-invoked only; audits for drift from PHILOSOPHY.md, IMPLEMENTATION_STRATEGY.md, TESTING_STRATEGY.md; capped fan-out for whole; writes <plans-dir>/<ts>-philosophy-audit.md; reports per the review setting; offers to run /plan-impl:plan seeded with chosen findings.

## Context discovered during research

- **The running plugin is a stale cache.** Invoking this skill loaded `/Users/eoin/.claude/plugins/cache/plan-impl-skills/plan-impl/1.0.0/skills/plan` (May 15 copy, no plans-dir support). The marketplace is a `git` source (`known_marketplaces.json`), and `version: "1.0.0"` is pinned in both `plugin.json` and `marketplace.json`, so per the plugin docs the cache is never refreshed ([loading docs](https://code.claude.com/docs/en/plugins/loading.md)). Every change since May, including configurable plans-dir, has never run. This is the root cause to fix first.
- `${CLAUDE_PLUGIN_ROOT}` and `${CLAUDE_SKILL_DIR}` are substituted in plugin skill bodies and `allowed-tools` Bash rules; `` !`cmd` `` dynamic injection runs before the skill text reaches the model, unless `disableSkillShellExecution` is set ([skills docs](https://code.claude.com/docs/en/skills.md)). Observed directly: `${CLAUDE_PLUGIN_ROOT}` was substituted even inside skill arguments.
- Plannotator: the `plannotator_inbox` MCP tool provides `send_message` with `thread`, `attachments`, `:::question` blocks with `Stopped:`; replies arrive in the session by themselves when idle. `plannotator inbox off|on` applies only to Codex, Qwen Code and T3 Code, so for Claude Code "Inbox unavailable" means the tool is absent. Plannotator's own guidance prefers annotate review for sign-offs; the user has chosen Inbox for everything when `review=inbox`.
- Claude Code reads `AGENTS.md` natively; user-global instructions are `~/.claude/CLAUDE.md`; auto-memory is `~/.claude/projects/<project>/memory/` ([memory docs](https://code.claude.com/docs/en/memory.md)).
- `implement` has `disable-model-invocation: true`, so Claude cannot chain into it after an asynchronous Inbox approval (see Open questions).
- No `~/.plan-impl/` exists on this machine; backward compat is for other users.

## § High-level plan

### Modules that change

| Path | Change |
|---|---|
| `.claude-plugin/plugin.json`, `.claude-plugin/marketplace.json` | Remove pinned `version` so the git commit SHA is the version and every push refreshes installs. Bump description. |
| `skills/scripts/plan-impl-config.sh` | **New.** Single config resolver. Replaces `find-plans-dir.sh` and `find-reference.sh`. |
| `skills/scripts/find-plan.sh` | **New.** Resolves the plan pair (high-level + impl) for a slug, path, or "latest". |
| `skills/scripts/resolve-scope.sh` | **New.** Resolves philosophize scope to a base ref and file list. |
| `skills/scripts/*.test.sh` | New tests for all three scripts; `find-plans-dir.test.sh` replaced (cases carried over). |
| `skills/scripts/find-plans-dir.sh`, `find-reference.sh`, `find-plans-dir.test.sh` | **Deleted.** |
| `skills/shared/REVIEW.md` | **New.** The review protocol: gates, reports, reply handling, Feedback Log, lessons-to-persist table. Not under `references/` because it is not user-overridable. |
| `skills/plan/SKILL.md` | Config injection, real timestamp, `Status:` header, narrowed description, gate via REVIEW.md. |
| `skills/implement/SKILL.md` | Config injection, `find-plan.sh`, fix RED_FLAGS/verify bugs, gate via REVIEW.md, implementation-done report. |
| `skills/verify/SKILL.md` | Reviewer subagent, findings file, report via REVIEW.md, lessons via REVIEW.md. |
| `skills/philosophize/SKILL.md` | **New skill.** |
| `skills/handoff/SKILL.md`, `skills/pickup/SKILL.md` | Optional project arg, repo-root keying, legacy fallback, qualified names, handoff report via REVIEW.md. |
| `skills/process-feedback/` | **Deleted.** Its reusable parts (Feedback Log, lessons table) move into REVIEW.md. |
| `skills/references/TESTING_STRATEGY.md` | Fix numbering; generalize the HEAD-branch rule. |
| `README.md` | See Documentation. |

### Workflow: before and after

```mermaid
flowchart LR
  subgraph Before
    P1[/plan/] --> C1[user edits file inline] --> F1[/process-feedback/] --> G1{"go ahead" in chat} --> I1[/implement A/] --> G2{"go ahead" in chat} --> I2[/implement B/] --> V1[/verify in same context/]
  end
```

```mermaid
flowchart LR
  P[/plan/] --> R1["REVIEW.md gate: high-level"]
  R1 -->|review=inbox| IB1["Inbox thread &lt;slug&gt;: plan attached + Approve? question, Stopped"]
  R1 -->|review=annotate| AN1["plannotator annotate gate:true"]
  IB1 --> RP["Reply: comments + answer"]
  AN1 --> RP
  RP --> H["REVIEW.md reply handling: apply comments, Feedback Log, lessons, Status update"]
  H -->|revise| R1
  H -->|approved| IA[/implement phase A/] --> R2[gate: impl detail] --> H2[reply handling] -->|approved| IBb[/implement phase B/]
  IBb --> V[/verify/] --> SA[reviewer subagent] --> RR["REVIEW.md report: findings file + question-multi"]
```

### Config resolution

```mermaid
flowchart TD
  A[skill loads] --> B["!`plan-impl-config.sh` injected into skill text"]
  B --> C{per-project file ~/.plan-impl/projects/&lt;sanitized-root&gt;}
  C -->|key=value lines| K
  C -->|single bare line| L[treated as plans_dir=line]
  L --> K
  K[merge: per-project > ~/.plan-impl/config > legacy ~/.plan-impl/plans-dir > defaults] --> O["stdout: plans_dir, review, reference.* (absolute), warnings"]
```

Output contract of `plan-impl-config.sh` (no args, run from anywhere inside the repo):

```
plans_dir=/abs/path
review=inbox
reference.PHILOSOPHY.md=/abs/path/PHILOSOPHY.md
reference.IMPLEMENTATION_STRATEGY.md=/abs/path/IMPLEMENTATION_STRATEGY.md
reference.TESTING_STRATEGY.md=/abs/path/TESTING_STRATEGY.md
warning=<zero or more lines>
```

Config file grammar (both files):

```
# comments and blank lines ignored; whitespace around key and value trimmed; last wins
plans_dir=~/plans/<project>        # ~, <project> (repo basename), relative = repo root
references_dir=./philosophy        # each doc falls back to the plugin default if absent there
review=inbox                       # inbox | annotate; invalid -> inbox + warning
```

Rules:
- Every path printed is absolute; relative values resolve against `git rev-parse --show-toplevel` (or `pwd` outside git), never the current subdirectory.
- Unknown keys and invalid values never fail the script: they default and emit `warning=` lines (define errors out of existence).
- Legacy: `~/.plan-impl/plans-dir` is read as `plans_dir` when `~/.plan-impl/config` has none. If `./philosophy/` or `~/.plan-impl/philosophy/` exists but `references_dir` is unset, emit a warning naming the line to add; do not use them implicitly.

Each skill starts with:

```markdown
## Configuration

!`bash ${CLAUDE_PLUGIN_ROOT}/skills/scripts/plan-impl-config.sh`

If the block above is not key=value output, run that command yourself. Use these values
everywhere below; surface any `warning=` lines to the user once.
```

`find-plan.sh [slug | path]` contract (reads `plans_dir` from the resolver itself, so callers do not pass it):

```
slug=<slug>
high_level=/abs/...-high-level.md     # empty if none
impl=/abs/...-impl.md                 # empty if none
```

"Latest" means the lexicographically last `*-high-level.md` by timestamp prefix; other files in the plans dir (`*-verify.md`, `*-philosophy-audit.md`) are ignored.

Plan files gain a `Status:` line under the title: `draft -> approved -> detailed -> impl-approved -> implemented -> verified`. `implement` determines its phase from Status first, falling back to today's file-existence inference for legacy plans without the line.

### Review protocol (`skills/shared/REVIEW.md`)

Two operations every skill uses, so no skill knows Plannotator details:

- **Gate** (stop until approved): inputs are stage name, slug, files.
  - `review=inbox`: load `plannotator_inbox` via ToolSearch; `send_message` with `thread=<slug>`, `attachments=<files>`, a 2-3 line summary, and a `:::question` block "Approve <stage>?" with choices `Approve` / `Revise per my comments`, plus `Stopped: waiting for <stage> approval` and a one-sentence `Stakes:` line (what approval unlocks). Gate questions stay open: never self-answer them with a `Decided:` reply even when the Inbox suggests it, because approval is the person's sign-off. End the turn. If the tool is unavailable, the call errors, or the send result says the Inbox is off (it stays off until the person first runs `plannotator inbox` themselves; observed here as `plannotator inbox status` state `never_started`, and as an MCP tool that was registered but answered "no hook answered this call" after a plugin reload), tell the user and use annotate for this run. Never turn the Inbox on for them.
  - `review=annotate`: `plannotator` tool, `action: annotate`, `target: <files>`, `gate: true`. End the turn.
- **Report** (no stop): inputs are kind, slug, summary, files, optional decisions.
  - `inbox`: `send_message` into the same `thread=<slug>` with attachments; decisions as `:::question-multi` (for example, which findings to act on) with `Holds up:`.
  - `annotate`: summarize in chat and open the report file with `annotate` (no gate).
- **Reply handling** (when a Plannotator reply or Inbox reply arrives for a plan-impl thread):
  1. Apply each comment to the file it targets.
  2. Append comments verbatim with context to a `### Feedback Log` at the end of that file, chronological.
  3. Identify reusable lessons and suggest destinations (table below); never write them automatically.
  4. If the answer is Approve with no comments, update `Status:` and continue to the next stage (see Open question 1). If there were comments, re-run the same Gate with the revised files.

Lessons table (corrected):

| Lesson type | Destination |
|---|---|
| How plans are written or executed | The plan-impl plugin skill files (`skills/<name>/SKILL.md` in the plugin repo) |
| Personal style or workflow preferences | `~/.claude/CLAUDE.md` |
| Project conventions or constraints | Project `CLAUDE.md` or `AGENTS.md` |
| Non-obvious project context | Auto-memory, `~/.claude/projects/<project>/memory/` |
| Design principle, implementation or testing norm | The doc under `references_dir`; if unset, suggest setting `references_dir` and copying the plugin default there |

### Skill-by-skill changes

**plan**
- Description narrowed: "Create a high-level plan for a change that spans multiple files or modules, or needs design decisions. Use when the user asks for a plan, or asks to build or change something non-trivial. Not for one-line fixes or small edits."
- Timestamp from `` !`date -u +%Y-%m-%d-%H%M` ``.
- Writes `Status: draft`; ends with REVIEW.md Gate (stage "high-level plan", files = the high-level plan).

**implement**
- Loads all three references from config (fixes the RED_FLAGS.md reference; Red Flags live in PHILOSOPHY.md).
- Uses `find-plan.sh $ARGUMENTS` and Status to choose phase.
- Phase A ends with Gate (files = high-level + impl). Phase B ends by invoking `plan-impl:verify` with the Skill tool, then a Report "implementation done".
- Keeps "no git add/commit unless asked".

**verify**
- Uses `find-plan.sh`. Spawns a fresh `general-purpose` subagent with: both plan paths, the diff range, PHILOSOPHY.md red flags, and the three-category rubric (Deviations, Omissions, Additions), returning findings with file:line, plan said / actually happened.
- Main session writes `<plans_dir>/<ts>-<slug>-verify.md`, then Report with a `:::question-multi` of findings to act on, then lessons via REVIEW.md. Makes no changes until the user picks.

**philosophize** (new)
- Frontmatter: `disable-model-invocation: true`, `argument-hint: "[diff | branch [base] | whole | <path/glob>]"`.
- `resolve-scope.sh $ARGUMENTS` prints `scope=`, `base=` (sha or empty), and `file=` lines. Default with no argument: on a non-default branch, branch vs merge-base with the default branch plus uncommitted; on a clean default branch, prints `scope=ask` and the skill asks the user which scope.
- Default branch: `git symbolic-ref --short refs/remotes/origin/HEAD`, falling back to `main`, then `master`.
- Review: `diff`/`branch`/path scopes use one reviewer subagent; `whole` groups files by top-level directory and runs at most 6 reviewer subagents (larger repos: batch directories into 6 groups; tell the user the file count first). Each reviewer gets all three reference docs and returns findings: `{file:line, principle or red flag, doc, evidence, why it matters, suggested direction, confidence}`.
- Adversarial pass: one fresh subagent re-checks every finding against the code and marks CONFIRMED or REJECTED with a reason; rejected ones are listed separately, not dropped silently.
- Writes `<plans_dir>/<ts>-<scope>-philosophy-audit.md` grouped by doc then principle; Report with `:::question-multi` of findings; for chosen findings, invokes `plan-impl:plan` via the Skill tool with a starting prompt built from them and the audit file path.

**handoff / pickup**
- Project argument optional in both. Default store key: the sanitized repo root (same scheme as config, for example `~/.handoff/_Users_eoin_workspace_x/`). An explicit name still works for cross-directory handoffs.
- `pickup` with no arg: looks for the sanitized-root store, then falls back to the legacy basename store and says so.
- Argument parsing uses `$ARGUMENTS[0]` and the rest instead of prose splitting.
- All messages use `/plan-impl:handoff` and `/plan-impl:pickup`.
- handoff ends with a Report into Inbox thread `handoff: <project>` with the handoff file attached.

**references/TESTING_STRATEGY.md**
- Renumber 1-4. Generalize the HEAD rule: "Test helpers that change shared state (working directory, git HEAD, environment variables) must document the state they leave behind, and tests that depend on that state should set it in the test body where the intent is visible."

### Tests

All bash, same harness style as the current `find-plans-dir.test.sh` (temp HOME, temp repo, `assert_eq`).

`skills/scripts/plan-impl-config.test.sh` (replaces `find-plans-dir.test.sh`; its 7 cases carried over, marked *):
1. `no config files gives defaults` *
2. `global plans_dir expands ~ and <project>` *
3. `per-project relative plans_dir wins over global` *
4. `per-project absolute plans_dir` *
5. `empty per-project value falls through` *
6. `whitespace-only global value falls through to default` *
7. `non-git dir falls back to pwd` *
8. `legacy per-project bare line is plans_dir`
9. `legacy ~/.plan-impl/plans-dir honored when config has no plans_dir`
10. `relative paths resolve against repo root when run from a subdirectory`
11. `comments, blank lines and surrounding whitespace ignored; last value wins`
12. `references_dir doc present is used`
13. `references_dir missing doc falls back to plugin default`
14. `invalid review value warns and defaults to inbox`
15. `review=annotate honored`
16. `legacy philosophy dir present without references_dir emits warning and is not used`
17. `all printed paths are absolute`

`skills/scripts/find-plan.test.sh`:
1. `latest pair chosen by timestamp prefix, not mtime`
2. `verify and philosophy-audit files are ignored`
3. `slug argument selects matching pair`
4. `path to impl file finds its high-level sibling`
5. `high-level without impl prints empty impl`
6. `missing plans dir prints empty values and exits 0`

`skills/scripts/resolve-scope.test.sh`:
1. `diff scope lists uncommitted and untracked files`
2. `branch scope uses merge-base with default branch`
3. `branch scope with explicit base`
4. `no argument on feature branch is branch plus uncommitted`
5. `no argument on clean default branch prints scope=ask`
6. `path scope expands glob relative to repo root`
7. `default branch falls back to main without origin/HEAD`
8. `whole scope lists tracked files`

Removed deliberately: none of the old cases; `find-reference.sh` had no tests. Skills themselves have no automated tests; the impl plan will include a manual smoke checklist (`claude plugin validate`, one run of each skill with `--plugin-dir`, one Inbox round trip, one annotate round trip).

### Documentation

`README.md`:
- **Installation / Requirements:** add Plannotator as a requirement (install line, `plannotator_inbox` tool needed for `review=inbox`).
- **Local development:** replace the 4-step symlink + JSON editing with `claude --plugin-dir /path/to/plan-impl-skills` and `/reload-plugins`; explain that `version` is intentionally unset so installs track commits; how to clear a stale cache.
- **Skills table:** remove process-feedback, add philosophize, update handoff/pickup invocations.
- **Workflow:** rewrite around Inbox/annotate gates; describe the Feedback Log and `Status:` line.
- **The plans directory:** keep; mention verify and audit files living alongside plans. "Plans as a source-control artifact": keep, but replace the process-feedback paragraph with how Plannotator comments land in the Feedback Log.
- **Configuring the plans directory** becomes **Configuration**: the config grammar, the three keys, resolution order, legacy compatibility, the `philosophy/` migration line.
- **Reference documents / Overriding the defaults:** rewrite around `references_dir`; remove "anywhere in your project".
- **The `~/.handoff/` store:** new keying, legacy fallback; remove the "Known limitation: basename collisions" section.

`docs/superpowers/specs/2026-06-30-configurable-plans-dir-design.md`: historical; leave unchanged.

## Cross Check

**Red Flags**

- **Information Leakage.** Today the plans-dir path, the reference-resolution rule, the "latest plan" rule, the lessons table and (soon) Plannotator calling conventions are each repeated across 4-6 skills. Mitigation: one resolver script, one `find-plan.sh`, one `REVIEW.md`. Skills name an operation ("Gate", "Report") and never the Inbox fields.
- **Temporal Decomposition.** process-feedback was a step in a sequence (after the user edits, before implement). Replacing it with "reply handling" tied to the review protocol organizes by what the data is (a reply to a gate), not when it happens.
- **Pass-Through Method.** Risk: `find-plan.sh` could become a thin wrapper over `ls | sort | tail`. It earns its place by owning the pairing rule and the exclusion of verify/audit files, which every caller otherwise re-derives.
- **Punting Complexity.** The resolver never fails on bad config: defaults plus warnings. The Inbox-unavailable case falls back to annotate inside REVIEW.md rather than making every skill handle it.
- **Shallow Module.** `REVIEW.md` must stay a protocol (Gate, Report, Reply), not a copy of Plannotator docs; skills should not need to know `thread`, `attachments` or question syntax.
- **Hard to Name.** `review` as a key is a little vague; alternatives `review_via`, `review_surface`. Keeping `review` (short, values are self-explanatory); flagged for the user.

**High-Level Cross Checks**

- **Correctness.**
  - Asynchronous gates: an Inbox reply arrives in a later turn, possibly after compaction. Mitigation: the `Status:` line in the plan file is the source of truth; the gate message names the next step; reply handling re-reads Status before acting.
  - Approval misread: only an explicit `Approve` answer with no outstanding comments advances Status.
  - Dynamic injection disabled (`disableSkillShellExecution`) or `${CLAUDE_PLUGIN_ROOT}` not expanded inside `` !`...` ``: each skill instructs running the command itself when the block is not key=value. Verify the expansion order in Phase A.
  - "Latest plan" now ignores verify/audit files that will live in the same directory; without this, `implement` could pick an audit file.
  - `--plugin-dir` alongside the installed copy of the same plugin: verify which wins in Phase A, document it.
- **Performance.** The resolver runs once per skill load (milliseconds). `philosophize whole` is the only expensive path: capped at 6 reviewer subagents plus one adversarial pass, with a file-count heads-up first.
- **Data Integrity.**
  - Existing user config (`~/.plan-impl/plans-dir`, bare-line per-project files) keeps working via legacy rules and tests 8-9.
  - Projects relying on implicit `./philosophy/` silently lose their overrides. Mitigation: explicit warning with the exact `references_dir=` line to add (test 16), plus a README migration note. Flagged as an intentional breaking change.
  - Existing `~/.handoff/<basename>/` stores remain readable through pickup's fallback.
  - Existing plans without `Status:` keep today's phase inference.
  - Users with process-feedback in muscle memory get "unknown skill"; README notes the removal.

## Decisions

1. **Chaining after an Inbox approval:** remove `disable-model-invocation` from `implement`; its description says to invoke it only when the plan's `Status:` records approval.
2. **Key name:** `review`.
3. **Implicit `./philosophy/` discovery:** dropped; the resolver warns with the exact `references_dir=` line to add.
4. **Stale cache:** let `claude plugin update` replace it after the version change; delete by hand only if it persists.

### Feedback Log

- 2026-12-17, Plannotator review pn-b85f2c: all four open questions marked "Looks good" on the recommended option (implement may be model-invoked after recorded approval; key `review`; accept dropping implicit `./philosophy/`; let plugin update clear the stale cache).
