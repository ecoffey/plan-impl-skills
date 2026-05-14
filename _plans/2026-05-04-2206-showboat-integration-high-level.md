# Showboat Integration -- High-Level Plan

## Starting Prompt

Integrate showboat (https://github.com/simonw/showboat) into the plan-impl skills plugin. Showboat is a CLI tool that creates executable markdown documents mixing commentary, runnable code blocks, and captured output -- proof-of-work for agents. Two integration points: (1) Add an optional final step to the implement skill that produces a `_plans/<slug>-demo.md` using showboat exec for key commands (tests, example invocations), gated on showboat being in PATH. (2) Add an optional step to the verify skill that runs test commands through showboat exec and produces a `_plans/<slug>-verify.md` as a reproducible audit artifact. Both should be opt-in based on PATH check.

---

## § High-Level Plan

### What Is Showboat

Showboat is a CLI tool with the following key commands:

```
showboat init <file> <title>        Create a new demo document
showboat note <file> [text]         Append prose commentary
showboat exec <file> <lang> [code]  Run code, capture output, append both to doc
showboat verify <file>              Re-run all code blocks and diff outputs
showboat pop <file>                 Remove the most recent entry (for recovering from errors)
```

The `exec` command prints captured output to stdout and exits with the same code as the command -- so the agent can see the output and react to failures in real time. Output is still written to the doc regardless of exit code; use `pop` to remove a failed entry.

### Modules Changed

| File | Change |
|---|---|
| `skills/implement/SKILL.md` | Add optional Phase B post-step: showboat demo document |
| `skills/verify/SKILL.md` | Add optional Step 3a: showboat verify document |
| `README.md` | Document showboat as an optional dependency, describe the two artifacts |

### Flow: Implement Skill (Phase B addition)

```
Phase B: Execute plan
        │
        ▼
  Implementation complete
        │
        ▼
  Check: command -v showboat >/dev/null 2>&1
        │
   ┌────┴────┐
  yes        no
   │          │
   ▼          ▼
Create      Skip (note
demo doc    to user)
   │
   ▼
showboat init _plans/<slug>-demo.md "<feature name> demo"
showboat note ... "What was implemented"
showboat exec ... <lang> <test command>       ← captures test output
showboat exec ... <lang> <example invocation> ← captures usage proof
```

### Flow: Verify Skill (new Step 3a)

```
Step 3: Adversarial review
        │
        ▼
  Step 3a (new): Check for showboat
        │
   ┌────┴────┐
  yes        no
   │          │
   ▼          ▼
Create      Continue
verify doc  prose-only
   │
   ▼
showboat init _plans/<slug>-verify.md "Verify: <slug>"
showboat note ... "Verification scope"
showboat exec ... bash <test command>    ← reproducible test proof
showboat exec ... bash <lint/type check> ← if applicable
```

### Key Design Decisions

**Opt-in via PATH check, not config.** Gating on `command -v showboat` means zero friction for projects that don't use it and zero config for those that do. This follows "define errors out of existence" -- no error case, just a conditional path.

**Agent sees exec output in real time.** Because `showboat exec` prints stdout, the agent can catch failures (non-zero exit) and call `showboat pop` before moving on. This means the demo/verify doc only contains successful runs -- it's not a log, it's proof.

**Slug derivation.** The demo and verify file names derive from the existing plan slug (already present in `_plans/` as `YYYY-MM-DD-HHmm-<slug>-high-level.md`). Strip the `-high-level` suffix and append `-demo.md` or `-verify.md`. This keeps all artifacts for a feature co-located.

**What to exec in the demo doc.** The implement skill should infer sensible commands from the plan (test suite invocation, a representative CLI/API call if applicable). If no obvious command exists, skip exec and note only.

**What to exec in the verify doc.** The verify skill should run the same test commands it would have run mentally during review -- test suite, type checker, linter if present. This makes the verify artifact a reproducible audit trail rather than prose assertion.

### Red Flag Check

| Red Flag | Assessment |
|---|---|
| **Information Leakage** | None: showboat logic stays inside each skill's final step, not spread across multiple steps. |
| **Pass-Through** | None: each skill step is doing real work (running commands, capturing output). |
| **Punting Complexity** | Mild risk: "infer sensible commands from the plan" is vague. Mitigated by the fallback to note-only if no command is obvious. The impl plan (Phase A) should make this explicit. |
| **Shallow Module** | Not applicable -- this is additive steps, not a new abstraction. |

### Documentation Changes

**README.md:** Add a section "Optional: Showboat" explaining:
- What it is and where to install it
- That both skills detect it automatically via PATH
- The two artifacts produced (`-demo.md`, `-verify.md`)

### What Is Not Changing

- The plan skill -- showboat is an output artifact of implementation and verification, not planning.
- The process-feedback skill -- unrelated.
- PHILOSOPHY.md -- already updated separately this session.
- Any config files -- opt-in is PATH-based, no settings needed.
