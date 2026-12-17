# plan-impl

A Claude Code plugin providing a structured plan → implement → verify workflow, with reviews
in [Plannotator](https://github.com/backnotprop/plannotator).

## Requirements

- **Plannotator.** Every review gate and report goes through it: the Plannotator Inbox by default,
  or annotate reviews (see [Configuration](#configuration)). Install it and its Claude Code
  plugin, then run `plannotator inbox` once to turn the Inbox on.

## Installation

```bash
/plugin marketplace add ecoffey/plan-impl-skills
/plugin install plan-impl@plan-impl-skills
```

The plugin deliberately has no pinned `version`, so each commit is a new version and
`claude plugin update plan-impl@plan-impl-skills` always picks up the latest. If your skills
seem out of date, check what loaded with `claude plugin list`, then run the update.

## Local development

Run Claude Code with the plugin loaded straight from your clone:

```bash
claude --plugin-dir /path/to/plan-impl-skills
```

Edits take effect after `/reload-plugins`. Validate before committing:

```bash
claude plugin validate /path/to/plan-impl-skills
for t in skills/scripts/*.test.sh; do bash "$t" || exit 1; done
```

## Skills

| Skill | Invocation | Auto-triggers? | Description |
|-------|------------|----------------|-------------|
| plan | `/plan-impl:plan <description>` | Yes, for non-trivial changes | Creates a high-level plan and sends it for review |
| implement | `/plan-impl:implement [slug or plan-path]` | After a recorded approval | Writes the implementation detail plan, or executes an approved one with TDD |
| verify | `/plan-impl:verify [slug or plan-path]` | Yes | Fresh-context adversarial review of the implementation against the plan |
| philosophize | `/plan-impl:philosophize [diff \| branch [base] \| whole \| <path/glob>]` | No | Audits code for drift from the reference documents and offers a plan to fix it |
| handoff | `/plan-impl:handoff [--project <name>] [context]` | Yes | Writes a handoff document so a later session can continue |
| pickup | `/plan-impl:pickup [--project <name>]` | Yes | Loads the most recent handoff document |

`process-feedback` was removed: Plannotator comments now come back to the session directly.

## Workflow

1. `/plan-impl:plan <what you want to build>`: Claude researches, writes a high-level plan to
   the plans directory, and sends it to your Inbox with an **Approve?** question.
2. Comment on the attached plan in Plannotator and answer. Claude applies your comments, logs
   them in the plan's `### Feedback Log`, suggests where reusable lessons could be saved, and
   asks again until you approve.
3. On approval Claude runs `/plan-impl:implement`, writes the implementation detail plan, and
   sends both plans for the next approval.
4. On approval Claude implements with TDD, then runs `/plan-impl:verify`: a fresh subagent
   reviews the work against the plans and you pick which findings to act on.

All messages for one plan share one Inbox thread, named after the plan's slug. The high-level
plan's `Status:` line tracks where it stands:
`draft → approved → detailed → impl-approved → implemented → verified`.

### Auditing for drift

`/plan-impl:philosophize` reviews the current branch (or `diff`, `whole`, a path or glob)
against PHILOSOPHY.md, IMPLEMENTATION_STRATEGY.md and TESTING_STRATEGY.md, writes a numbered
audit file to the plans directory, and offers to start `/plan-impl:plan` for the findings you
pick.

### Cross-session handoff

1. `/plan-impl:handoff [context]`: Claude writes a handoff document from your context (free-form
   text, a plan file path, or this conversation) to `~/.handoff/`.
2. In the new session: `/plan-impl:pickup`. Use `--project <name>` on both to hand off between
   different directories.

## The plans directory

Plans live in `_plans/` at the root of your project by default (see
[Configuration](#configuration)). Each piece of work produces:

| File | Purpose |
|------|---------|
| `YYYY-MM-DD-HHmm-<slug>-high-level.md` | Architecture-level plan: affected modules, data-flow diagrams, key signatures, `Status:` |
| `YYYY-MM-DD-HHmm-<slug>-impl.md` | Step-by-step execution plan: every file touched, exact code, test cases, doc updates |
| `YYYY-MM-DD-HHmm-<slug>-verify.md` | Findings from `/plan-impl:verify` |
| `YYYY-MM-DD-HHmm-<scope>-philosophy-audit.md` | Findings from `/plan-impl:philosophize` |

The timestamp prefix (UTC) keeps files sorted; "the latest plan" always means the last
high-level plan by that prefix.

### Plans as a source-control artifact

Plan files are designed to be **committed alongside the code they describe**. Checking them in
gives you:

- A durable record of *why* a change was shaped the way it was, not just *what* changed
- A natural surface for **peer review**: teammates can comment on the plan in a pull request
  before a single line of production code is written
- An audit trail that links intent (the high-level plan) to execution (the impl plan) to outcome
  (the code diff and the verify file), with every review comment preserved in the Feedback Log

## Configuration

Settings are personal to your machine and live under `~/.plan-impl/`; they are never committed
to the target project. Both files are optional and use `key=value` lines (`#` starts a comment;
the last value wins):

| File | Applies to |
|------|------------|
| `~/.plan-impl/config` | Every repo |
| `~/.plan-impl/projects/<project-key>` | One repo; wins over the global file |

`<project-key>` is the repo's absolute path with `%` written as `%25`, `_` as `%5F`, and then
every `/` replaced by `_` (so `/Users/me/work/project-x` becomes `_Users_me_work_project-x`).
The resolver prints it as `project_key=`:

```bash
cd /path/to/repo && bash <plugin>/skills/scripts/plan-impl-config.sh | grep project_key
```

Git worktrees use their main checkout's key (and its name for `<project>`), so per-project
settings and handoffs follow you into worktrees; relative paths still resolve against the
worktree itself.

| Key | Default | Meaning |
|-----|---------|---------|
| `plans_dir` | `_plans` | Where plans go. `~` and `<project>` (the repo's directory name) expand; relative paths are relative to the repo root. |
| `references_dir` | (plugin defaults) | A folder holding your own PHILOSOPHY.md, IMPLEMENTATION_STRATEGY.md and/or TESTING_STRATEGY.md. Any document missing from it falls back to the plugin's default. |
| `review` | `inbox` | `inbox`: gates and reports go to the Plannotator Inbox with the files attached. `annotate`: gates open a Plannotator annotate review and reports go to chat. If the Inbox is unavailable, that run falls back to `annotate`. |

Example: all plans under your home directory, but one repo keeps committed docs and plans:

```
# ~/.plan-impl/config
plans_dir=~/plans/<project>

# ~/.plan-impl/projects/_Users_me_work_project-x
plans_dir=./design/plans
references_dir=./design/principles
```

To see what a repo resolves to, run `bash <plugin>/skills/scripts/plan-impl-config.sh` inside it.

### Upgrading from older versions

- `~/.plan-impl/plans-dir` and per-project files holding a single bare path still work as
  `plans_dir`.
- Project keys for repo paths containing `_` or `%` changed (they are now percent-encoded so no two
  paths share a key). Rename such a repo's per-project file and handoff store to the new
  `project_key`.
- A `philosophy/` folder in your repo, or `~/.plan-impl/philosophy/`, is **no longer used
  automatically**. The skills print a warning with the exact `references_dir=` line to add.

## Reference documents

The plugin ships default reference documents in `skills/references/`:

| File | Purpose |
|------|---------|
| `PHILOSOPHY.md` | Software design principles (derived from "A Philosophy of Software Design") used during planning, review and audits |
| `IMPLEMENTATION_STRATEGY.md` | TDD red-green-refactor cycle enforced during implementation |
| `TESTING_STRATEGY.md` | Testing guidelines: prefer integration tests, minimize mocks, write specific assertions |

Override any of them with `references_dir` (see [Configuration](#configuration)).

## The `~/.handoff/` store

```
~/.handoff/
  <project-key>/                         ← default: one store per repo
    YYYY-MM-DD-HHmm-<slug>-handoff.md    ← most recent is used by /plan-impl:pickup
  <name>/                                ← when --project <name> is used
```

Each handoff document contains: Goal, Current state, Next steps, Key files, Open questions, and
optional Context snippets. Stores from older versions, keyed by the repo's directory name, are
still found by `/plan-impl:pickup`.

```bash
ls ~/.handoff/                                    # all stores
ls ~/.handoff/<project-key>/ | sort | tail -1     # the most recent handoff in one store
rm -rf ~/.handoff/<project-key>/                  # delete a store
```

## License

MIT
