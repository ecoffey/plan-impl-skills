---
name: philosophize
description: >
  Audit the codebase, or a targeted subset, for drift from the project's PHILOSOPHY.md,
  IMPLEMENTATION_STRATEGY.md and TESTING_STRATEGY.md. Reports deviations and offers to
  create a plan to bring the code back into alignment.
disable-model-invocation: true
argument-hint: "[diff | branch [base] | whole | <path/glob>]"
allowed-tools:
  - Bash(bash ${CLAUDE_PLUGIN_ROOT}/skills/scripts/plan-impl-config.sh:*)
  - Bash(date:*)
  - Bash(shasum:*)
  - Bash(bash ${CLAUDE_PLUGIN_ROOT}/skills/scripts/resolve-scope.sh:*)
  - mcp__plannotator__plannotator
  - mcp__plannotator__plannotator_inbox
---

## Configuration

!`bash ${CLAUDE_PLUGIN_ROOT}/skills/scripts/plan-impl-config.sh`

Current UTC time: !`date -u +%Y-%m-%d-%H%M`

If either line above is not command output, run those commands yourself. Use these values
everywhere below. Mention any `warning=` lines to the user once.

## Instructions

### Step 1: Resolve the scope

Arguments: `$ARGUMENTS`

Run `bash ${CLAUDE_PLUGIN_ROOT}/skills/scripts/resolve-scope.sh` with each argument wrapped in
single quotes, for example `resolve-scope.sh 'src/**/*.py'` or `resolve-scope.sh 'branch' 'develop'`
(none for no arguments). Unquoted, the shell expands globs before the script sees them. It prints `scope=`,
`base=`, and one `file=` line per file in scope (relative to `repo_root`).

- `scope=ask`: you are on a clean default branch. Ask the user which scope they want (`diff`,
  `branch <base>`, `whole`, or a path or glob) and run the script again with it.
- `scope=error`: tell the user the `warning=` line and stop.
- No `file=` lines: tell the user nothing is in scope and stop.

Leave out files that cannot carry design (lockfiles, generated code, vendored code, binaries,
images) and say how many you left out.

### Step 2: Load the principles

Note the paths `reference.PHILOSOPHY.md`, `reference.IMPLEMENTATION_STRATEGY.md` and
`reference.TESTING_STRATEGY.md`. Read them yourself, so you can judge the findings in Step 4.

### Step 3: Review

Each reviewer is a `general-purpose` subagent started with the Agent tool. Give each one the
three reference paths, `repo_root`, its files, `base` (when set, it reviews what changed since
`base`, reading whole files only for context; when empty, it reviews the files as they are), and
this brief:

> Read the three reference documents in full. Then review the files you were given for drift
> from them: code that breaks a principle, shows a Red Flag, or contradicts the implementation
> or testing strategy (for example production code without tests that exercise it, heavy
> mocking where a real process would do, assertions too broad to fail). Report only real,
> specific drift. For each finding give:
> `file:line` | principle or red flag | document | evidence (quote or describe the code) | why
> it matters | suggested direction | confidence (high, medium, low).
> Report "none" if you find nothing. Do not edit any files.

- `diff`, `branch` or a path scope: one reviewer with every file.
- `whole`: tell the user the file count first. Group files by top-level directory, merge
  small groups so there are at most 6, and start one reviewer per group in parallel.

### Step 4: Adversarial pass

Start one more `general-purpose` subagent with every finding and the three reference paths. Its
brief: for each finding, open the code and mark it CONFIRMED or REJECTED with a one-line reason;
reject findings that misread the code, misapply a principle, or duplicate another finding.
Do not edit any files.

Then check its verdicts yourself, using the principles you read in Step 2.

### Step 5: Write the audit

Write `<plans_dir>/<UTC time>-<scope>-philosophy-audit.md`:

```markdown
# Philosophy audit: <scope> (<base short sha, or "working tree">)

Files reviewed: <n> (<m> left out: <kinds>)

## <Document>
### <Principle or red flag>
1. `file:line`: <evidence>. Why it matters: <...>. Direction: <...>. Confidence: <...>.

## Rejected findings
- `file:line`: <claim>. Rejected because <reason>.
```

Number findings once across the whole file, so the user can refer to them by number.

### Step 6: Report and offer a plan

Read `${CLAUDE_PLUGIN_ROOT}/skills/shared/REVIEW.md` and run its **Report** with:
- kind: "philosophy audit"
- thread: `philosophize: <scope>`
- files: the audit file
- summary: findings per document, and the two or three that matter most
- decisions: a `:::question-multi` "Which findings should a plan address?" listing each
  confirmed finding by number
- on_answer: "invoke `plan-impl:plan` with the Skill tool for the picked findings in
  `<audit file>`, as described in Step 6"

When the user picks findings, invoke the `plan-impl:plan` skill with the Skill tool. Its
argument: "Bring the code back into alignment with the project's principles, addressing findings
<numbers> from <audit file path>", followed by those findings verbatim.
