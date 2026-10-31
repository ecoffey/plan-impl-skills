# Configurable plans directory

## Starting Prompt

> Currently these planning skills always write to the repo `_plans` directory. I actually want to make the location where plans go configurable on a per project and per user basis. The use case I'm looking to support is a "global" setting saying "all plans go to ~/plans/<project>". And then in project X being able to say "plans go in repo root ./special-plans". Does that make sense?

## Problem

All plan-impl skills (`plan`, `implement`, `process-feedback`, `verify`, `handoff`) hardcode `_plans/` at the repo root as the location for plan files. The user wants this configurable:

- A global, personal default (e.g. "all my plans go to `~/plans/<project>`" instead of inside each repo).
- A per-project override for specific repos (e.g. "in project X, plans go in `./special-plans`" instead of the global default).

Both settings are personal/local to the user's machine — not committed to the target project's repo. This differs from the existing `PHILOSOPHY.md`/`IMPLEMENTATION_STRATEGY.md`/`TESTING_STRATEGY.md` override cascade (`skills/scripts/find-reference.sh`), which resolves project-committed files first. The plans directory setting instead lives entirely under `~/.plan-impl/`.

## Config files

No JSON, no parser dependency (`node`/`jq`) — plain text files, following the
same file-existence-cascade spirit as `find-reference.sh`, adapted for the
fact that a plans-dir setting is a value (a path) rather than a whole
document.

Two flat files under `~/.plan-impl/`, both optional:

- **Per-project override**: `~/.plan-impl/projects/<sanitized-repo-root>`,
  where `<sanitized-repo-root>` is the absolute repo-root path with every
  `/` replaced by `_` (e.g. `/Users/eoin/workspace/project-x` →
  `_Users_eoin_workspace_project-x`). File contents (first line, trimmed) is
  the plans directory for that repo — a relative path (resolved against the
  repo root) or an absolute path.
- **Global template**: `~/.plan-impl/plans-dir`. File contents (first line,
  trimmed) is a template such as `~/plans/<project>`, where `<project>` is
  substituted with the basename of the repo root. Supports a leading `~` for
  home-directory expansion.

Both files are personal to the user's machine — nothing here is committed to
the target project's repo, so a teammate running the same skills in the same
repo never inherits your override.

If a file does not exist, or exists but is empty/whitespace-only, resolution
falls through to the next level (see below). A missing file is not an error.

## Resolution order

Most specific wins:

1. `~/.plan-impl/projects/<sanitized-repo-root>`, if that file exists and is non-empty
2. `~/.plan-impl/plans-dir` template, with `<project>` substituted, if that file exists and is non-empty
3. `_plans` at the repo root (today's hardcoded default — used whenever neither file applies)

`<repo-root>` is determined via `git rev-parse --show-toplevel`; if that fails (not a git repo), the current working directory is used as the repo root.

## `find-plans-dir.sh`

New script at `skills/scripts/find-plans-dir.sh`, following the calling convention already established by `find-reference.sh` (invoked via `allowed-tools`, output captured as the resolved path).

Behavior:
1. Resolve `<repo-root>` as described above, and derive `<sanitized-repo-root>` by replacing `/` with `_`.
2. Check `~/.plan-impl/projects/<sanitized-repo-root>`; if present and non-empty, resolve its contents (expand leading `~`, resolve relative paths against `<repo-root>`) and print.
3. Otherwise check `~/.plan-impl/plans-dir`; if present and non-empty, substitute `<project>` with the repo-root basename, expand leading `~`, resolve relative results against `<repo-root>`, and print.
4. Otherwise print `<repo-root>/_plans`.

Pure bash/`tr`/`cat` — no JSON parsing, no new runtime dependency. Everything is a plain-text read, so there's no "malformed" state to guard against beyond "empty or missing," both of which fall through by design (never an error).

The script does not create the directory. Directory/file creation continues to happen where skills already write plan files (`mkdir -p` semantics via the `Write` tool, same as today).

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
- New section "Configuring the plans directory" (near the existing "The `_plans/` directory" section) documenting the two override files, resolution order, how to compute `<sanitized-repo-root>`, and examples for both the global-template and per-project-override use cases.
- Update "The `_plans/` directory" section heading/wording to clarify `_plans/` is the *default* location, not the only one.

## Testing

Since these are prompt-driven skills rather than a traditional codebase, "tests" here means verifying `find-plans-dir.sh` directly:

- Neither override file exists → prints `<repo-root>/_plans`
- Only `~/.plan-impl/plans-dir` exists, containing `~/plans/<project>` → prints `~/plans/<repo-basename>`, expanded
- Only `~/.plan-impl/projects/<sanitized-repo-root>` exists for the current repo → prints that file's resolved path (relative and absolute variants)
- Both exist for the current repo → the `projects/` entry wins
- `~/.plan-impl/plans-dir` exists but is empty/whitespace-only → falls back to the next level, no error
- Run from a non-git directory → repo root falls back to `pwd`

These are shell-level checks run against the script directly (e.g. temp `HOME`, temp git repo) rather than through the skills themselves.

## Red flags / cross-check

- **Template injection**: `<project>` substitution must not allow path traversal beyond intent — repo basename is used as-is; this is a personal local config the user controls, so no untrusted input is involved. No mitigation needed beyond noting it.
- **Config drift across machines**: since this is explicitly personal/local (not repo-committed), a teammate running the same skills in the same repo won't see the override. This is intentional per the user's requirement, but worth documenting clearly so it isn't mistaken for a team setting later.
- **Sanitized-filename collisions**: replacing `/` with `_` to derive a per-project override filename could theoretically collide if two distinct repo-root paths sanitize to the same string (e.g. a directory literally named with underscores mirroring another path's slashes). This is a personal, user-controlled namespace with low cardinality in practice; not mitigated further, but worth noting.
