# Configurable plans directory

## Starting Prompt

> Currently these planning skills always write to the repo `_plans` directory. I actually want to make the location where plans go configurable on a per project and per user basis. The use case I'm looking to support is a "global" setting saying "all plans go to ~/plans/<project>". And then in project X being able to say "plans go in repo root ./special-plans". Does that make sense?

## Problem

All plan-impl skills (`plan`, `implement`, `process-feedback`, `verify`, `handoff`) hardcode `_plans/` at the repo root as the location for plan files. The user wants this configurable:

- A global, personal default (e.g. "all my plans go to `~/plans/<project>`" instead of inside each repo).
- A per-project override for specific repos (e.g. "in project X, plans go in `./special-plans`" instead of the global default).

Both settings are personal/local to the user's machine — not committed to the target project's repo. This differs from the existing `PHILOSOPHY.md`/`IMPLEMENTATION_STRATEGY.md`/`TESTING_STRATEGY.md` override cascade (`skills/scripts/find-reference.sh`), which resolves project-committed files first. The plans directory setting instead lives entirely under `~/.plan-impl/`.

## Config file

`~/.plan-impl/config.json`:

```json
{
  "plansDir": "~/plans/<project>",
  "projects": {
    "/Users/eoin/workspace/project-x": "./special-plans"
  }
}
```

- `plansDir` (optional, string): global default template applied to any repo without a specific override. `<project>` is substituted with the basename of the repo root. Supports a leading `~` for home-directory expansion.
- `projects` (optional, object): map from absolute repo-root path to a plans directory for that repo. The value may be:
  - a relative path (e.g. `./special-plans`), resolved against that repo's root
  - an absolute path
- If the file does not exist, or a given key is absent, resolution falls through to the next level (see below). A missing config file is not an error.

## Resolution order

Most specific wins:

1. `projects[<repo-root>]`, if the current repo root is a key in the config
2. `plansDir` template, with `<project>` substituted, if set
3. `_plans` at the repo root (today's hardcoded default — used whenever no config applies)

`<repo-root>` is determined via `git rev-parse --show-toplevel`; if that fails (not a git repo), the current working directory is used as the repo root.

## `find-plans-dir.sh`

New script at `skills/scripts/find-plans-dir.sh`, following the calling convention already established by `find-reference.sh` (invoked via `allowed-tools`, output captured as the resolved path).

Behavior:
1. Resolve `<repo-root>` as described above.
2. If `~/.plan-impl/config.json` exists, parse it with `node -e '...'` (Node is guaranteed available in a Claude Code environment, avoiding a new dependency like `jq`).
3. Apply the resolution order above.
4. Print the resolved **absolute** plans directory path to stdout. Always succeeds — worst case prints `<repo-root>/_plans`.

The script does not create the directory. Directory/file creation continues to happen where skills already write plan files (`mkdir -p` semantics via the `Write` tool, same as today).

Malformed JSON in the config file: the script falls back to the `_plans` default and does not error out, so a broken personal config never blocks planning work.

## Skill changes

Each of the following skills currently references `_plans/` as a literal path. Each will instead call `find-plans-dir.sh` early (same step-0-style pattern as the existing `find-reference.sh` calls) and use the resolved path everywhere `_plans/` is currently referenced:

| Skill | Current references | Change |
|---|---|---|
| `plan` | Step 1: creates `_plans/YYYY-MM-DD-HHmm-<slug>-high-level.md` | Resolve plans dir first; create file there |
| `implement` | Step 0: reads most recent plan in `_plans/`; Phase A: writes `_plans/YYYY-MM-DD-HHmm-<slug>-impl.md` | Resolve plans dir first; read/write there |
| `process-feedback` | Finds most recently modified file in `_plans/` when no argument given | Resolve plans dir first; search there |
| `verify` | Step 1: finds most recent high-level/impl pair in `_plans/` | Resolve plans dir first; search there |
| `handoff` | Step 3: checks whether `_plans/` exists in cwd, lists contents | Resolve plans dir first; check that location |

`pickup` is unaffected — it only deals with `~/.handoff/`, not plan files.

Each skill's `allowed-tools` frontmatter gains a `Bash(bash ~/.claude/plugins/marketplaces/plan-impl-skills/skills/scripts/find-plans-dir.sh:*)` entry alongside the existing `find-reference.sh` entry (where present).

## Backward compatibility

No config file, or a config file that doesn't mention a given repo: identical behavior to today — plans go in `_plans/` at the repo root. Existing `_plans/` directories and files already on disk are untouched; this change only affects where *new* plan files are written and where skills look for the *most recent* plan going forward. Users with existing `_plans/` content who don't want to configure anything see zero behavior change.

## Documentation updates

`README.md`:
- New section "Configuring the plans directory" (near the existing "The `_plans/` directory" section) documenting the config file schema, resolution order, and examples for both the global-template and per-project-override use cases.
- Update "The `_plans/` directory" section heading/wording to clarify `_plans/` is the *default* location, not the only one.

## Testing

Since these are prompt-driven skills rather than a traditional codebase, "tests" here means verifying `find-plans-dir.sh` directly:

- No config file → prints `<repo-root>/_plans`
- Config file with only `plansDir: "~/plans/<project>"` → prints `~/plans/<repo-basename>`, expanded
- Config file with a `projects` entry matching the current repo root → prints that entry's resolved path (relative and absolute variants)
- Config file with both set, current repo present in `projects` → `projects` entry wins
- Malformed JSON in config file → falls back to `<repo-root>/_plans`, no error
- Run from a non-git directory → repo root falls back to `pwd`

These are shell-level checks run against the script directly (e.g. temp `HOME`, temp git repo) rather than through the skills themselves.

## Red flags / cross-check

- **Template injection**: `<project>` substitution must not allow path traversal beyond intent — repo basename is used as-is; this is a personal local config the user controls, so no untrusted input is involved. No mitigation needed beyond noting it.
- **Config drift across machines**: since this is explicitly personal/local (not repo-committed), a teammate running the same skills in the same repo won't see the override. This is intentional per the user's requirement, but worth documenting clearly so it isn't mistaken for a team setting later.
