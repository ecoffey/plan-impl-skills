# plan-impl overhaul: implementation detail

High-level plan: `_plans/2026-12-17-1852-plan-impl-overhaul-high-level.md` (Status lives there).

## § Implementation Detail

### Verified facts (checked during Phase A, 2026-12-17)

- verified: `git symbolic-ref --short refs/remotes/origin/HEAD` prints `origin/main` here; it fails without a remote HEAD.
- verified: `git ls-files -- ':(glob)skills/scripts'` lists every file under the directory; `':(glob)skills/**/SKILL.md'` recurses; a pattern with no match prints nothing and exits 0.
- verified: the system bash is 3.2.57. Empty arrays under `set -u` are an error there, so the scripts keep warnings in a string, not an array. `shopt -s nullglob` and `${var//pat/rep}` work.
- verified with a throwaway plugin under `claude -p --plugin-dir`:
  - `${CLAUDE_PLUGIN_ROOT}` is substituted in the skill body and inside `` !`...` `` commands.
  - `$ARGUMENTS` is substituted inside `` !`...` `` (empty when no arguments).
  - `` !`...` `` runs only at the start of a line or after whitespace; `KEY=!`cmd`` is left as literal text.
  - Injected commands need permission: without a matching `allowed-tools` entry, `-p` fails with "Shell command permission check failed". `Bash(bash ${CLAUDE_PLUGIN_ROOT}/skills/scripts/<x>.sh:*)` and `Bash(date:*)` grant it.
  - `--plugin-dir` wins over the installed copy of the same plugin: the draft `pickup` answered with its new message.
- verified: `claude plugin validate` passes on the full draft (one pre-existing warning: no plugin icon).
- verified: the plan pair shares a slug, not a timestamp (`2026-05-14-1626-handoff-pickup-skills-high-level.md` pairs with `2026-05-14-1645-handoff-pickup-skills-impl.md`), so pairing is by slug.
- verified: `~/.gitignore_global` ignores `_plans/` on this machine, so plans here are never committed. Not changed by this plan; noted for the user.
- All three test suites below pass against the drafted scripts (10 + 26 + 13 assertions). Mutation check: breaking the bare-line rule, the dirty-default-branch rule, and the slug-exact glob each made exactly the guarding test fail.

### Deviations from the high-level plan (cross check)

1. **handoff project argument is a flag, `--project <name>`, not a positional first word.** An optional positional name cannot be told apart from the first word of free-form context. pickup accepts `--project <name>` or a bare name (it takes no context).
2. **handoff Report thread is `handoff: <slug>`**, not `handoff: <project>`: one thread per piece of work, matching the rest of the protocol.
3. **The resolver also prints `repo_root=` and `project_key=`.** handoff and pickup need the key; printing it keeps the sanitizing rule in one place.
4. **New `skills/scripts/test-lib.sh`** holds `assert_eq`, `field`, `count_lines` and `finish`, shared by the three suites instead of copying `assert_eq` three times.
5. **resolve-scope with no argument on a dirty default branch uses `diff`.** The high-level plan only covered the clean case (`ask`).
6. **`whole` scope is tracked files only.** Untracked files are often scratch.
7. **More tests than the high-level plan listed:** extra cases are named in the Tests section; none listed there were dropped.
8. **`Status:` lives only in the high-level plan.** The impl plan points to it, so there is one source of truth.
9. **Every skill that injects `date` gets `Bash(date:*)` in `allowed-tools`**, required by the verified permission behaviour.

### Call-site grep

`grep -rn "find-plans-dir\|find-reference\|process-feedback\|marketplaces/plan-impl-skills\|RED_FLAGS" --exclude-dir=.git .` finds live references only in:
- `README.md` (lines 17, 44, 66, 74, 105, 160): replaced wholesale in Step 9.
- `skills/{plan,implement,verify,handoff,process-feedback}/SKILL.md`: replaced or deleted in Steps 5 to 8.
- `skills/scripts/find-plans-dir.sh`, `find-plans-dir.test.sh`, `find-reference.sh`: deleted in Step 4.

Historical documents keep their references on purpose: `docs/superpowers/specs/2026-06-30-configurable-plans-dir-design.md`, `_plans/2026-05-14-*`, `_plans/2026-07-03-0128-configurable-plans-dir-impl.md`.

No type or parameter-list changes: this is a shell-and-markdown codebase.

### Execution order (TDD)

Each script follows red, green, refactor: write the test file, run it and watch it fail (the script does not exist yet), add the script, run it to green. Skills have no automated tests; the smoke checklist in Step 11 covers them.

#### Step 1: shared test helpers

Create `skills/scripts/test-lib.sh`:

~~~bash
# Shared helpers for the *.test.sh scripts. Source it; do not run it.
PASS=0
FAIL=0

assert_eq() {
  local desc="$1" expected="$2" actual="$3"
  if [ "$expected" = "$actual" ]; then
    PASS=$((PASS+1)); echo "PASS: $desc"
  else
    FAIL=$((FAIL+1)); echo "FAIL: $desc"; echo "  expected: $expected"; echo "  actual:   $actual"
  fi
}

# field KEY OUTPUT: the value of the first KEY= line in OUTPUT.
field() { printf '%s\n' "$2" | sed -n "s/^$1=//p" | head -n1; }

# count_lines KEY OUTPUT: how many KEY= lines OUTPUT has.
count_lines() { printf '%s\n' "$2" | grep -c "^$1=" || true; }

finish() {
  echo
  echo "Passed: $PASS, Failed: $FAIL"
  [ "$FAIL" -eq 0 ]
}
~~~

#### Step 2: config resolver (red, then green)

Create `skills/scripts/plan-impl-config.test.sh`, run `bash skills/scripts/plan-impl-config.test.sh` (expect failures: no script), then create `skills/scripts/plan-impl-config.sh` and `chmod +x` both. Run again: `Passed: 26, Failed: 0`.

~~~bash
#!/usr/bin/env bash
set -u
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
SCRIPT="$SCRIPT_DIR/plan-impl-config.sh"
PLUGIN_REFS="$(cd "$SCRIPT_DIR/../references" && pwd -P)"
. "$SCRIPT_DIR/test-lib.sh"

TESTHOME="$(mktemp -d)"
REPO="$(mktemp -d)"
NONGIT="$(mktemp -d)"
trap 'rm -rf "$TESTHOME" "$REPO" "$NONGIT"' EXIT

( cd "$REPO" && git init -q && mkdir -p sub/deeper )
REPO="$(cd "$REPO" && git rev-parse --show-toplevel)"
NONGIT="$(cd "$NONGIT" && pwd -P)"
TESTHOME="$(cd "$TESTHOME" && pwd -P)"
KEY="$(printf '%s' "$REPO" | tr '/' '_')"
CFG="$TESTHOME/.plan-impl"
PROJ="$CFG/projects/$KEY"

# run [DIR]: run the resolver from DIR (default: repo root) with the test HOME.
run() { (cd "${1:-$REPO}" && HOME="$TESTHOME" bash "$SCRIPT"); }
reset() { rm -rf "$CFG" "$REPO/philosophy"; mkdir -p "$CFG/projects"; }

reset
OUT="$(run)"
assert_eq "no config files gives defaults: plans_dir" "$REPO/_plans" "$(field plans_dir "$OUT")"
assert_eq "no config files gives defaults: review" "inbox" "$(field review "$OUT")"
assert_eq "no config files gives defaults: reference" "$PLUGIN_REFS/PHILOSOPHY.md" "$(field reference.PHILOSOPHY.md "$OUT")"
assert_eq "no config files gives defaults: project_key" "$KEY" "$(field project_key "$OUT")"
assert_eq "no config files gives defaults: no warnings" "0" "$(count_lines warning "$OUT")"

reset
echo 'plans_dir=~/plans/<project>' > "$CFG/config"
assert_eq "global plans_dir expands ~ and <project>" "$TESTHOME/plans/$(basename "$REPO")" "$(field plans_dir "$(run)")"

echo 'plans_dir=./special-plans' > "$PROJ"
assert_eq "per-project relative plans_dir wins over global" "$REPO/special-plans" "$(field plans_dir "$(run)")"

echo 'plans_dir=/abs/other-plans' > "$PROJ"
assert_eq "per-project absolute plans_dir" "/abs/other-plans" "$(field plans_dir "$(run)")"

echo 'plans_dir=' > "$PROJ"
assert_eq "empty per-project value falls through" "$TESTHOME/plans/$(basename "$REPO")" "$(field plans_dir "$(run)")"

reset
printf 'plans_dir=   \n' > "$CFG/config"
assert_eq "whitespace-only global value falls through to default" "$REPO/_plans" "$(field plans_dir "$(run)")"

reset
assert_eq "non-git dir falls back to pwd" "$NONGIT/_plans" "$(field plans_dir "$(run "$NONGIT")")"

reset
echo './legacy-plans' > "$PROJ"
assert_eq "legacy per-project bare line is plans_dir" "$REPO/legacy-plans" "$(field plans_dir "$(run)")"

reset
echo '~/old/<project>' > "$CFG/plans-dir"
assert_eq "legacy ~/.plan-impl/plans-dir honored when config has no plans_dir" "$TESTHOME/old/$(basename "$REPO")" "$(field plans_dir "$(run)")"
echo 'plans_dir=~/new' > "$CFG/config"
assert_eq "config plans_dir beats legacy plans-dir file" "$TESTHOME/new" "$(field plans_dir "$(run)")"

reset
echo 'plans_dir=./rel' > "$PROJ"
assert_eq "relative paths resolve against repo root when run from a subdirectory" "$REPO/rel" "$(field plans_dir "$(run "$REPO/sub/deeper")")"

reset
printf '# a comment\n\n  plans_dir = ./first  \nplans_dir=./second   # trailing comment\nreview=annotate\n' > "$CFG/config"
OUT="$(run)"
assert_eq "comments, blank lines and whitespace ignored; last value wins" "$REPO/second" "$(field plans_dir "$OUT")"
assert_eq "review=annotate honored" "annotate" "$(field review "$OUT")"

reset
mkdir -p "$TESTHOME/refs"
echo custom > "$TESTHOME/refs/PHILOSOPHY.md"
echo 'references_dir=~/refs' > "$CFG/config"
OUT="$(run)"
assert_eq "references_dir doc present is used" "$TESTHOME/refs/PHILOSOPHY.md" "$(field reference.PHILOSOPHY.md "$OUT")"
assert_eq "references_dir missing doc falls back to plugin default" "$PLUGIN_REFS/TESTING_STRATEGY.md" "$(field reference.TESTING_STRATEGY.md "$OUT")"

reset
echo 'references_dir=./nope' > "$PROJ"
assert_eq "missing references_dir warns" "1" "$(count_lines warning "$(run)")"

reset
echo 'review=sometimes' > "$CFG/config"
OUT="$(run)"
assert_eq "invalid review value defaults to inbox" "inbox" "$(field review "$OUT")"
assert_eq "invalid review value warns" "1" "$(count_lines warning "$OUT")"

reset
echo 'colour=blue' > "$CFG/config"
assert_eq "unknown key warns" "1" "$(count_lines warning "$(run)")"

reset
mkdir -p "$REPO/philosophy"
echo custom > "$REPO/philosophy/PHILOSOPHY.md"
OUT="$(run)"
assert_eq "legacy philosophy dir is not used implicitly" "$PLUGIN_REFS/PHILOSOPHY.md" "$(field reference.PHILOSOPHY.md "$OUT")"
assert_eq "legacy philosophy dir emits a warning" "1" "$(count_lines warning "$OUT")"

reset
echo 'plans_dir=rel' > "$PROJ"
echo 'references_dir=refs' >> "$PROJ"
OUT="$(run "$REPO/sub")"
NONABS="$(printf '%s\n' "$OUT" | grep -E '^(repo_root|plans_dir|reference\.[A-Z_]+\.md)=' | grep -vE '^[^=]+=/' || true)"
assert_eq "all printed paths are absolute" "" "$NONABS"

finish
~~~

~~~bash
#!/usr/bin/env bash
# Resolves plan-impl configuration for the current repo and prints key=value lines:
#   repo_root=, project_key=, plans_dir=, review=, reference.<DOC>=, warning= (zero or more)
# Sources, most specific wins:
#   1. ~/.plan-impl/projects/<project_key>   key=value; a lone bare line means plans_dir (legacy)
#   2. ~/.plan-impl/config                   key=value
#   3. ~/.plan-impl/plans-dir                legacy plans_dir template
#   4. defaults: plans_dir=_plans, review=inbox, references from the plugin
# Every printed path is absolute. Never fails: bad input becomes a default plus a warning.
set -u

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
PLUGIN_REFS="$(cd "$SCRIPT_DIR/../references" && pwd -P)"
REPO_ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd -P)"
PROJECT="$(basename "$REPO_ROOT")"
PROJECT_KEY="$(printf '%s' "$REPO_ROOT" | tr '/' '_')"
CONFIG_HOME="$HOME/.plan-impl"
PROJECT_FILE="$CONFIG_HOME/projects/$PROJECT_KEY"
GLOBAL_FILE="$CONFIG_HOME/config"
LEGACY_PLANS_FILE="$CONFIG_HOME/plans-dir"
REFERENCE_DOCS="PHILOSOPHY.md IMPLEMENTATION_STRATEGY.md TESTING_STRATEGY.md"

plans_dir=""
references_dir=""
review=""
WARNINGS=""

warn() { WARNINGS="${WARNINGS}warning=$1
"; }

trim() {
  local s="$1"
  s="${s#"${s%%[![:space:]]*}"}"
  s="${s%"${s##*[![:space:]]}"}"
  printf '%s' "$s"
}

# set_key FILE KEY VALUE: empty values are ignored so they fall through to lower layers.
set_key() {
  [ -z "$3" ] && return 0
  case "$2" in
    plans_dir) plans_dir="$3" ;;
    references_dir) references_dir="$3" ;;
    review) review="$3" ;;
    *) warn "unknown key '$2' in $1" ;;
  esac
}

# read_config FILE ALLOW_BARE: a line without '=' is plans_dir only when ALLOW_BARE is yes.
read_config() {
  local file="$1" allow_bare="$2" line
  [ -f "$file" ] || return 0
  while IFS= read -r line || [ -n "$line" ]; do
    case "$line" in \#*|*[[:space:]]\#*) line="${line%%#*}" ;; esac
    line="$(trim "$line")"
    [ -z "$line" ] && continue
    case "$line" in
      *=*) set_key "$file" "$(trim "${line%%=*}")" "$(trim "${line#*=}")" ;;
      *)
        if [ "$allow_bare" = yes ]; then
          set_key "$file" plans_dir "$line"
        else
          warn "ignored line without '=' in $file: $line"
        fi
        ;;
    esac
  done < "$file"
}

# resolve_path VALUE: expands ~ and <project>; relative paths resolve against the repo root.
resolve_path() {
  local raw="$1"
  raw="${raw//<project>/$PROJECT}"
  case "$raw" in
    "~") raw="$HOME" ;;
    "~/"*) raw="$HOME/${raw#\~/}" ;;
  esac
  raw="${raw#./}"
  case "$raw" in
    /*) printf '%s\n' "$raw" ;;
    *) printf '%s\n' "$REPO_ROOT/$raw" ;;
  esac
}

if [ -f "$LEGACY_PLANS_FILE" ]; then
  set_key "$LEGACY_PLANS_FILE" plans_dir "$(trim "$(head -n1 "$LEGACY_PLANS_FILE")")"
fi
read_config "$GLOBAL_FILE" no
read_config "$PROJECT_FILE" yes

case "$review" in
  ""|inbox) review=inbox ;;
  annotate) ;;
  *) warn "invalid review value '$review' (use inbox or annotate); using inbox"; review=inbox ;;
esac

refs_abs=""
if [ -n "$references_dir" ]; then
  refs_abs="$(resolve_path "$references_dir")"
  [ -d "$refs_abs" ] || warn "references_dir $refs_abs does not exist; using plugin defaults"
else
  [ -d "$REPO_ROOT/philosophy" ] && warn "$REPO_ROOT/philosophy is no longer used implicitly; add 'references_dir=./philosophy' to $PROJECT_FILE"
  [ -d "$CONFIG_HOME/philosophy" ] && warn "$CONFIG_HOME/philosophy is no longer used implicitly; add 'references_dir=~/.plan-impl/philosophy' to $GLOBAL_FILE"
fi

printf 'repo_root=%s\n' "$REPO_ROOT"
printf 'project_key=%s\n' "$PROJECT_KEY"
printf 'plans_dir=%s\n' "$(resolve_path "${plans_dir:-_plans}")"
printf 'review=%s\n' "$review"
for doc in $REFERENCE_DOCS; do
  if [ -n "$refs_abs" ] && [ -f "$refs_abs/$doc" ]; then
    printf 'reference.%s=%s\n' "$doc" "$refs_abs/$doc"
  else
    printf 'reference.%s=%s\n' "$doc" "$PLUGIN_REFS/$doc"
  fi
done
printf '%s' "$WARNINGS"
~~~

#### Step 3: plan finder and scope resolver (red, then green)

Same cycle for each pair. Expected totals: `find-plan.test.sh` 10 passed, `resolve-scope.test.sh` 13 passed.

`skills/scripts/find-plan.test.sh`:

~~~bash
#!/usr/bin/env bash
set -u
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
SCRIPT="$SCRIPT_DIR/find-plan.sh"
. "$SCRIPT_DIR/test-lib.sh"

TESTHOME="$(mktemp -d)"
REPO="$(mktemp -d)"
trap 'rm -rf "$TESTHOME" "$REPO"' EXIT
( cd "$REPO" && git init -q )
REPO="$(cd "$REPO" && git rev-parse --show-toplevel)"
P="$REPO/_plans"

run() { (cd "$REPO" && HOME="$TESTHOME" bash "$SCRIPT" "$@"); }

OUT="$(run)"
assert_eq "missing plans dir prints empty values: slug" "" "$(field slug "$OUT")"
assert_eq "missing plans dir prints empty values: high_level" "" "$(field high_level "$OUT")"

mkdir -p "$P"
touch "$P/2026-01-02-1000-beta-high-level.md"
touch "$P/2026-01-02-1100-beta-impl.md"
touch "$P/2026-01-01-0900-alpha-high-level.md"
# alpha is older by name but newest by mtime: name must win
sleep 1; touch "$P/2026-01-01-0900-alpha-high-level.md"
OUT="$(run)"
assert_eq "latest pair chosen by timestamp prefix, not mtime: slug" "beta" "$(field slug "$OUT")"
assert_eq "latest pair: high_level" "$P/2026-01-02-1000-beta-high-level.md" "$(field high_level "$OUT")"
assert_eq "latest pair: impl with a different timestamp" "$P/2026-01-02-1100-beta-impl.md" "$(field impl "$OUT")"

touch "$P/2026-01-03-1200-beta-verify.md" "$P/2026-01-03-1300-whole-philosophy-audit.md"
assert_eq "verify and philosophy-audit files are ignored" "beta" "$(field slug "$(run)")"

OUT="$(run alpha)"
assert_eq "slug argument selects matching pair" "$P/2026-01-01-0900-alpha-high-level.md" "$(field high_level "$OUT")"
assert_eq "high-level without impl prints empty impl" "" "$(field impl "$OUT")"

touch "$P/2026-01-04-0900-alpha-beta-high-level.md"
assert_eq "slug that prefixes another slug matches exactly" "$P/2026-01-01-0900-alpha-high-level.md" "$(field high_level "$(run alpha)")"

OUT="$(run "$P/2026-01-02-1100-beta-impl.md")"
assert_eq "path to impl file finds its high-level sibling" "$P/2026-01-02-1000-beta-high-level.md" "$(field high_level "$OUT")"

finish
~~~

`skills/scripts/find-plan.sh`:

~~~bash
#!/usr/bin/env bash
# Resolves a plan pair. Usage: find-plan.sh [slug | path-to-a-plan-file]
# Prints slug=, high_level=, impl= (absolute paths; empty when absent). Always exits 0.
# Plan files are <YYYY-MM-DD-HHmm>-<slug>-high-level.md and <YYYY-MM-DD-HHmm>-<slug>-impl.md.
# The two files of a pair share a slug, not a timestamp. "Latest" means the last high-level
# file by timestamp prefix; other files in the plans dir (verify, audits) are ignored.
set -u
shopt -s nullglob

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
TS='[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]-[0-9][0-9][0-9][0-9]'
ARG="${1:-}"

slug_of() {
  local b
  b="$(basename "$1")"
  b="${b#????-??-??-????-}"
  b="${b%-high-level.md}"
  b="${b%-impl.md}"
  printf '%s' "$b"
}

# last_match DIR SUFFIX: lexicographically last file matching <TS>-SUFFIX, or nothing.
last_match() {
  local f last=""
  for f in "$1"/$TS-$2; do last="$f"; done
  printf '%s' "$last"
}

if [ -n "$ARG" ] && [ -f "$ARG" ]; then
  dir="$(cd "$(dirname "$ARG")" && pwd -P)"
  slug="$(slug_of "$ARG")"
else
  dir="$(bash "$SCRIPT_DIR/plan-impl-config.sh" | sed -n 's/^plans_dir=//p')"
  if [ -n "$ARG" ]; then
    slug="$ARG"
  else
    latest="$(last_match "$dir" '*-high-level.md')"
    slug=""
    [ -n "$latest" ] && slug="$(slug_of "$latest")"
  fi
fi

high=""
impl=""
if [ -n "$slug" ] && [ -d "$dir" ]; then
  high="$(last_match "$dir" "$slug-high-level.md")"
  impl="$(last_match "$dir" "$slug-impl.md")"
fi

printf 'slug=%s\nhigh_level=%s\nimpl=%s\n' "$slug" "$high" "$impl"
~~~

`skills/scripts/resolve-scope.test.sh`:

~~~bash
#!/usr/bin/env bash
set -u
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
SCRIPT="$SCRIPT_DIR/resolve-scope.sh"
. "$SCRIPT_DIR/test-lib.sh"

REPO="$(mktemp -d)"
NONGIT="$(mktemp -d)"
trap 'rm -rf "$REPO" "$NONGIT"' EXIT

run() { (cd "${DIR:-$REPO}" && bash "$SCRIPT" "$@"); }
files() { printf '%s\n' "$1" | sed -n 's/^file=//p' | tr '\n' ' ' | sed 's/ $//'; }
commit() { (cd "$REPO" && git add -A && git -c user.name=t -c user.email=t@t commit -qm "$1"); }

# Leaves HEAD on main with one commit containing src/a.py and docs/readme.md.
( cd "$REPO" && git init -q -b main && mkdir -p src/deep docs && echo a > src/a.py && echo r > docs/readme.md )
commit init

assert_eq "default branch falls back to main without origin/HEAD; clean main asks" "ask" "$(field scope "$(run)")"

echo b > "$REPO/src/a.py"
echo n > "$REPO/new.txt"
OUT="$(run)"
assert_eq "no argument on dirty default branch is diff" "diff" "$(field scope "$OUT")"
OUT="$(run diff)"
assert_eq "diff scope lists uncommitted and untracked files" "new.txt src/a.py" "$(files "$OUT")"
assert_eq "diff scope base is HEAD" "$(cd "$REPO" && git rev-parse HEAD)" "$(field base "$OUT")"
commit dirty

# Leaves HEAD on feature, one commit ahead of main, plus an uncommitted file.
( cd "$REPO" && git checkout -qb feature && echo c > src/deep/c.py )
commit feature
echo u > "$REPO/docs/u.md"
MB="$(cd "$REPO" && git merge-base HEAD main)"
OUT="$(run)"
assert_eq "no argument on feature branch is branch" "branch" "$(field scope "$OUT")"
assert_eq "branch scope uses merge-base with default branch" "$MB" "$(field base "$OUT")"
assert_eq "branch scope includes committed and uncommitted changes" "docs/u.md src/deep/c.py" "$(files "$OUT")"

( cd "$REPO" && git branch -q older HEAD~1 )
assert_eq "branch scope with explicit base" "docs/u.md src/deep/c.py" "$(files "$(run branch older)")"
assert_eq "branch scope with unknown base reports error" "error" "$(field scope "$(run branch nosuch)")"

assert_eq "whole scope lists tracked files only" "docs/readme.md new.txt src/a.py src/deep/c.py" "$(files "$(run whole)" | tr ' ' '\n' | LC_ALL=C sort | tr '\n' ' ' | sed 's/ $//')"
assert_eq "path scope expands glob relative to repo root" "src/a.py src/deep/c.py" "$(files "$(DIR="$REPO/docs" run 'src/**/*.py')")"
assert_eq "path scope accepts a directory" "src/a.py src/deep/c.py" "$(files "$(run ./src)")"

assert_eq "outside a git repo reports error" "error" "$(field scope "$(DIR="$NONGIT" run)")"

finish
~~~

`skills/scripts/resolve-scope.sh`:

~~~bash
#!/usr/bin/env bash
# Resolves a philosophize scope. Usage: resolve-scope.sh [diff | branch [base] | whole | <path/glob>]
# Prints scope=, base= (a commit to diff against, empty for whole/path), then one file= line
# per file in scope (relative to the repo root). Always exits 0.
#   diff         uncommitted changes vs HEAD, plus untracked files
#   branch [b]   changes since the merge-base with b (default branch if omitted), plus uncommitted
#   whole        every tracked file
#   <path/glob>  tracked files matching a git glob pathspec
#   (no arg)     branch on a non-default branch; diff on a dirty default branch; else scope=ask
# Keywords win over paths: use ./branch to mean a directory named branch.
set -u

if ! ROOT="$(git rev-parse --show-toplevel 2>/dev/null)"; then
  printf 'scope=error\nbase=\nwarning=not inside a git repository\n'
  exit 0
fi
cd "$ROOT" || exit 0

default_branch() {
  local b c
  b="$(git symbolic-ref --short refs/remotes/origin/HEAD 2>/dev/null)"
  if [ -n "$b" ]; then printf '%s' "${b#origin/}"; return; fi
  for c in main master; do
    if git show-ref --verify --quiet "refs/heads/$c"; then printf '%s' "$c"; return; fi
  done
  printf 'main'
}

# ref_for NAME: the local branch if it exists, else origin/NAME.
ref_for() {
  if git rev-parse --verify --quiet "$1^{commit}" >/dev/null; then printf '%s' "$1"; else printf 'origin/%s' "$1"; fi
}

changed_since() {
  { git diff --name-only "$1"; git ls-files --others --exclude-standard; } | LC_ALL=C sort -u
}

emit() {
  printf 'scope=%s\nbase=%s\n' "$1" "$2"
  sed 's/^/file=/'
}

mode="${1:-}"
if [ -z "$mode" ]; then
  current="$(git rev-parse --abbrev-ref HEAD)"
  if [ "$current" != "$(default_branch)" ]; then
    mode=branch
  elif [ -n "$(git status --porcelain)" ]; then
    mode=diff
  else
    printf 'scope=ask\nbase=\n'
    exit 0
  fi
fi

case "$mode" in
  diff)
    changed_since HEAD | emit diff "$(git rev-parse HEAD)"
    ;;
  branch)
    target="$(ref_for "${2:-$(default_branch)}")"
    if ! base="$(git merge-base HEAD "$target" 2>/dev/null)"; then
      printf 'scope=error\nbase=\nwarning=no merge-base between HEAD and %s\n' "$target"
      exit 0
    fi
    changed_since "$base" | emit branch "$base"
    ;;
  whole)
    git ls-files | emit whole ""
    ;;
  *)
    git ls-files -- ":(glob)${mode#./}" | emit path ""
    ;;
esac
~~~

#### Step 4: remove the old scripts and skill

`git rm` is not used (no staging unless asked); delete the files:

- `skills/scripts/find-plans-dir.sh`
- `skills/scripts/find-plans-dir.test.sh` (its 7 cases now live in `plan-impl-config.test.sh`, marked in the Tests section)
- `skills/scripts/find-reference.sh`
- `skills/process-feedback/` (whole directory)

#### Step 5: review protocol

Create `skills/shared/REVIEW.md`:

~~~markdown
# plan-impl review protocol

Every plan-impl skill hands work to the person through the three operations below. Skills say
which operation, with which inputs; only this file knows how Plannotator is called.

The `review` value comes from the skill's Configuration block: `inbox` (default) or `annotate`.

Plan state lives in the high-level plan's `Status:` line (the line under its title):

```
draft -> approved -> detailed -> impl-approved -> implemented -> verified
```

A plan without a `Status:` line is a legacy plan: infer its stage from which files exist.

## Gate: stop until the person approves

Inputs: **stage** (for example "high-level plan"), **slug**, **files** (absolute paths), **next**
(what approval unlocks, one sentence).

### review=inbox

1. Load the `plannotator_inbox` tool with ToolSearch (`+plannotator inbox`) if it is not loaded.
2. Call it with `action: send_message`:
   - `thread`: the slug
   - `subject`: `<slug>: <stage> ready for review`
   - `attachments`: the files
   - `idempotency_key`: `<slug>-<stage>-<the plan's current Status>`
   - `body`: two or three lines on what changed since the last gate (or what the plan covers, on the
     first gate), a link to each file, then:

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
3. End your turn. The reply arrives in this session by itself; do not wait or poll.

Never answer a gate question yourself with a `Decided:` reply, even when the Inbox suggests it:
approval is the person's sign-off.

### review=annotate

Call the `plannotator` tool with `action: annotate`, `target: <files>`, `gate: true`. End your turn.

### When the Inbox cannot be used

If `review=inbox` but the tool is missing, the call errors, or the result says the Inbox is off
(it stays off until the person first runs `plannotator inbox` themselves), tell the person in one
line and use the annotate gate for this run. Never turn the Inbox on for them.

## Report: hand over results without stopping

Inputs: **kind** (for example "verify findings"), **slug** (or a thread name), **summary**,
**files**, optional **decisions** (choices only the person can make).

- **review=inbox:** `send_message` with `thread` set to the slug (so the plan, its gates and its
  reports share one thread), the summary as the body, `attachments`, and any decisions as a
  `:::question-multi` block with `Recommended:` and a `Holds up:` line. Then end your turn or go
  on with work that does not depend on the answer.
- **review=annotate:** give the summary in chat, then open the main file with the `plannotator`
  tool, `action: annotate`, no gate. Ask any decisions in chat.
- Inbox unavailable: as for Gate, say so and use the annotate form.

## Reply: when an answer comes back

This applies to Plannotator annotate feedback and to Inbox replies on a plan-impl thread.

1. Re-read the high-level plan's `Status:` line: it, not memory, says which stage the reply is for.
2. For each comment on a file: make the change in that file, then append the comment verbatim,
   with enough surrounding context to stand on its own, to a `### Feedback Log` section at the
   end of that file. Keep the log chronological; date each entry and name its source (Inbox
   thread or Plannotator session id).
3. Look at the feedback as a whole and ask, for each piece: could this apply to future work, or
   only to this plan? For reusable lessons, suggest (never make) an update:

   | Lesson type | Destination |
   |---|---|
   | How plans are written or executed | The plan-impl plugin's own skill files (`skills/<name>/SKILL.md` in the plugin repo) |
   | Personal style or workflow preferences | `~/.claude/CLAUDE.md` |
   | Project conventions or constraints | The project's `CLAUDE.md` or `AGENTS.md` |
   | Non-obvious project context | Auto-memory, `~/.claude/projects/<project>/memory/` |
   | A design, implementation or testing principle | The matching doc under `references_dir`; if `references_dir` is unset, suggest setting it and copying the plugin default there first |

4. Then:
   - **Approve with no comments:** advance `Status:` one step and continue with the next stage
     (for a gate, invoke `plan-impl:implement` with the Skill tool and the plan path).
   - **Comments, or "Revise":** run the same Gate again with the revised files.
   - **An answer that asks something back or thinks out loud** is not a pick: reply in the same
     thread (`reply_to` the reply's id) and wait for a clear answer.
~~~

#### Step 6: plan and implement skills

Replace `skills/plan/SKILL.md` entirely:

~~~markdown
---
name: plan
description: >
  Create a high-level plan for a change that spans multiple files or modules, or
  needs design decisions. Use when the user asks for a plan, or asks to build or
  change something non-trivial. Not for one-line fixes or small edits.
argument-hint: "<description of what to implement or fix>"
allowed-tools:
  - Bash(bash ${CLAUDE_PLUGIN_ROOT}/skills/scripts/plan-impl-config.sh:*)
  - Bash(date:*)
  - mcp__plannotator__plannotator
  - mcp__plannotator__plannotator_inbox
---

## Configuration

!`bash ${CLAUDE_PLUGIN_ROOT}/skills/scripts/plan-impl-config.sh`

Current UTC time: !`date -u +%Y-%m-%d-%H%M`

If either line above is not command output, run `bash ${CLAUDE_PLUGIN_ROOT}/skills/scripts/plan-impl-config.sh`
and `date -u +%Y-%m-%d-%H%M` yourself. Use these values everywhere below. Mention any `warning=`
lines to the user once.

## Instructions

**DO NOT** enter built-in "Plan mode". Generate plan artifacts that the user can review and
edit directly.

### Step 0: Load design philosophy

Read the file at `reference.PHILOSOPHY.md`. Use its principles throughout planning, and work
through any Red Flags or Cross-Check checklists it defines when writing the plan.

### Step 1: Create the plan file

Create `<plans_dir>/<UTC time>-<slug>-high-level.md`, where `<slug>` is a short kebab-case
summary of the work. Start it with:

```markdown
# <Title>

Status: draft

## Starting Prompt

<the user's original prompt, verbatim>
```

### Step 2: Deep research

Research the relevant areas of the codebase thoroughly. Understand functions, methods, types,
tests, and how they relate. Read existing docs and plans for context.

Also identify which documentation files (README, ARCHITECTURE, DESIGN, CHANGELOG, about pages,
etc.) exist and whether they need updates to reflect the planned changes. Note any affected
sections.

### Step 3: Write the high-level plan

Append a **§ High-level plan** section containing:
- Which modules change
- Mermaid diagrams of how data or UX will flow differently
- ASCII diagrams of any UI layout changes
- Code snippets for core domain objects (models, key function signatures, DB schema changes, etc.)
- A summary of what tests will be written or updated: list every test by name. If a test from
  an earlier plan is being deliberately removed or replaced, call it out explicitly with the
  reason. Do NOT silently drop planned tests when writing implementation detail.
- Which documentation files need updates and what sections are affected

When the plan includes visual styling details (backgrounds, borders, colors, padding, font
sizes), mark each one as **required** or **optional**. Required items must appear in the impl
detail plan as concrete steps; optional items must be labelled so the verifier can tell
intentional omissions from accidents.

### Skill authoring conventions

When the plan includes skill definitions (SKILL.md files) that reference other skills in their
instructions or error messages, always use the fully qualified `/plugin:skill` name, not the
bare `/skill` name. Example: `/plan-impl:handoff`, not `/handoff`.

### Step 4: Cross check

Do an adversarial cross check using any Red Flags or Cross-Check checklists in PHILOSOPHY.md.
For each item that applies to the proposed design, call it out explicitly in the plan with a
note on how to mitigate or address it. End the plan with an **Open questions** section for
anything only the user can decide, each with your recommendation.

### Step 5: Gate

Read `${CLAUDE_PLUGIN_ROOT}/skills/shared/REVIEW.md` and run its **Gate** with:
- stage: "high-level plan"
- slug: the plan's slug
- files: the high-level plan
- next: "write the implementation-detail plan"

Ask the plan's Open questions as extra `:::question` blocks in the same message (inbox) or in
chat (annotate). Do NOT write implementation detail until the gate is approved.
~~~

Replace `skills/implement/SKILL.md` entirely. Note that `disable-model-invocation` is removed (Decision 1):

~~~markdown
---
name: implement
description: >
  Write the implementation-detail plan for an approved high-level plan, or execute an
  approved implementation-detail plan using TDD. Invoke only when the high-level plan's
  Status line records approval (approved or impl-approved), or when the user runs it.
argument-hint: "[plan slug or path to a plan file]"
allowed-tools:
  - Bash(bash ${CLAUDE_PLUGIN_ROOT}/skills/scripts/plan-impl-config.sh:*)
  - Bash(date:*)
  - Bash(bash ${CLAUDE_PLUGIN_ROOT}/skills/scripts/find-plan.sh:*)
  - mcp__plannotator__plannotator
  - mcp__plannotator__plannotator_inbox
---

## Configuration

!`bash ${CLAUDE_PLUGIN_ROOT}/skills/scripts/plan-impl-config.sh`

Current UTC time: !`date -u +%Y-%m-%d-%H%M`

Plan: !`bash ${CLAUDE_PLUGIN_ROOT}/skills/scripts/find-plan.sh $ARGUMENTS`

If any line above is not command output, run those commands yourself. Use these values
everywhere below. Mention any `warning=` lines to the user once.

## Instructions

### Step 0: Load references and determine the phase

Read the files at `reference.PHILOSOPHY.md`, `reference.IMPLEMENTATION_STRATEGY.md` and
`reference.TESTING_STRATEGY.md`. Use PHILOSOPHY.md (including its Red Flags) to guide design
decisions; follow IMPLEMENTATION_STRATEGY.md and TESTING_STRATEGY.md in Phase B.

Read `high_level` (and `impl` if set). Choose the phase from the high-level plan's `Status:`:

| Status | Phase |
|---|---|
| `approved` | A |
| `impl-approved` | B |
| `draft` or `detailed` | Stop: tell the user the plan is waiting on its gate, and link the Inbox thread if there is one |
| `implemented` or `verified` | Stop: tell the user it is done; offer `/plan-impl:verify` |
| missing (legacy plan) | A if `impl` is empty, else B, after the user confirms |

If `high_level` is empty, stop and tell the user no plan was found in `plans_dir`.

### Phase A: write the implementation detail

Create `<plans_dir>/<UTC time>-<slug>-impl.md` with a **§ Implementation Detail** section
containing:
- Exhaustive step-by-step instructions
- Every file touched with exact code snippets
- Test cases to add, remove, or update
- Documentation updates: for each affected doc file (README, DESIGN, ARCHITECTURE, CHANGELOG,
  about pages, etc.), list the specific sections to add, remove, or revise, with draft content
  or clear descriptions of the changes
- Code comment updates

Must be specific enough to execute without asking questions.

**CLI and external tool flags:** When the plan references specific CLI flags or output formats
for external tools (e.g. `--json`, `--format`, subcommand names), verify them against `--help`
before writing code that depends on them. Do not assume flag names or output shapes from
documentation or prior knowledge: run the tool and check. Record verified shapes in the plan as
notes (e.g. "verified: `qmd search --json` returns `file`, `title`, `snippet`, `score`") so
Phase B does not re-discover them.

**Cross check:** Re-read the high-level plan and the implementation plan you just wrote and make
sure they are consistent. Be thorough. Fix any issues in the implementation plan and list them
for the user. If there is ambiguity, add it to an Open questions section.

If any step adds, removes, or reorders a field or parameter on an existing type (struct, data
class, record, etc.), grep for *every* call site that constructs that type positionally, across
the whole repo, and confirm each one still binds correctly. A field inserted in the middle of a
parameter list is the highest-risk case: a positional call written before the change can
silently rebind an existing argument onto the new parameter instead of failing to compile, if
the two types happen to unify. List the grep and its result in the impl plan.

Set the high-level plan's `Status:` to `detailed`, then read
`${CLAUDE_PLUGIN_ROOT}/skills/shared/REVIEW.md` and run its **Gate** with:
- stage: "implementation detail"
- slug, files: the high-level plan and the impl plan
- next: "implement the plan with TDD"

Do NOT start Phase B until the gate is approved.

### Phase B: execute

Execute the impl plan following IMPLEMENTATION_STRATEGY.md and TESTING_STRATEGY.md.

Do **NOT** run `git add` or `git commit` unless the user explicitly asks.

When the implementation is finished:
1. Set `Status:` to `implemented`.
2. Invoke the `plan-impl:verify` skill with the Skill tool, passing the slug.
~~~

#### Step 7: verify and philosophize skills

Replace `skills/verify/SKILL.md` entirely:

~~~markdown
---
name: verify
description: >
  Adversarially review the actual implementation against the high-level and
  implementation detail plans, surface deviations, and suggest what to persist.
  Use when the user wants to audit completed work, check for drift from the
  plan, or run a post-implementation review.
argument-hint: "[plan slug or path to a plan file]"
allowed-tools:
  - Bash(bash ${CLAUDE_PLUGIN_ROOT}/skills/scripts/plan-impl-config.sh:*)
  - Bash(date:*)
  - Bash(bash ${CLAUDE_PLUGIN_ROOT}/skills/scripts/find-plan.sh:*)
  - mcp__plannotator__plannotator
  - mcp__plannotator__plannotator_inbox
---

## Configuration

!`bash ${CLAUDE_PLUGIN_ROOT}/skills/scripts/plan-impl-config.sh`

Current UTC time: !`date -u +%Y-%m-%d-%H%M`

Plan: !`bash ${CLAUDE_PLUGIN_ROOT}/skills/scripts/find-plan.sh $ARGUMENTS`

If any line above is not command output, run those commands yourself. Use these values
everywhere below. Mention any `warning=` lines to the user once.

## Instructions

### Step 1: Check the inputs

If `high_level` or `impl` is empty, stop and tell the user which plan file is missing.

### Step 2: Run the reviewer in a fresh context

You may have written this code; a reviewer that shares your reasoning is a weak adversary.
Spawn one `general-purpose` subagent with the Agent tool. Give it:
- the absolute paths of the high-level plan, the impl plan, and `reference.PHILOSOPHY.md`
- how to see the change: `git diff` against the commit before the work began if you know it,
  otherwise `git status` plus `git diff HEAD`, plus the plan's list of files
- this brief:

> Read both plans and PHILOSOPHY.md in full. From the plans, list the files meant to change, the
> behaviours, APIs and data structures that should change, explicit constraints ("do NOT use
> X"), and the tests and documentation updates required. Then compare against the actual code
> and report, adversarially (find real gaps; do not rubber-stamp):
> 1. **Deviations:** done differently than planned (unplanned files changed, planned files not
>    touched, different signatures or types, diverging logic, missing or extra behaviour).
> 2. **Omissions:** required tests not written, documentation skipped, impl-plan steps with no
>    corresponding change.
> 3. **Additions:** speculative code or features, refactors outside the stated scope.
> 4. **Red Flags:** any PHILOSOPHY.md Red Flag the new code introduces.
> For each finding give file:line, what the plan said, and what actually happened. Say "none"
> for an empty category. Do not edit any files.

### Step 3: Write the findings file

Write the subagent's findings to `<plans_dir>/<UTC time>-<slug>-verify.md`, grouped by the four
categories, each finding numbered. Do not change code, plans or config.

### Step 4: Lessons

Apply step 3 of REVIEW.md's **Reply** section (reusable lessons and where to persist them) to
the deviations and omissions, and keep the suggestions for the Report.

### Step 5: Report

Read `${CLAUDE_PLUGIN_ROOT}/skills/shared/REVIEW.md` and run its **Report** with:
- kind: "verify findings"
- slug, files: the verify file
- summary: counts per category and the two or three findings that matter most
- the lesson suggestions from Step 4
- decisions: a `:::question-multi` listing each finding, asking which to act on

If there are no findings at all, set `Status:` to `verified` and send the Report without
decisions.

Do not change anything until the user says which findings to act on. When they do, act on
those, then set `Status:` to `verified`.
~~~

Create `skills/philosophize/SKILL.md`:

~~~markdown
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

Run `bash ${CLAUDE_PLUGIN_ROOT}/skills/scripts/resolve-scope.sh $ARGUMENTS`. It prints `scope=`,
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

When the user picks findings, invoke the `plan-impl:plan` skill with the Skill tool. Its
argument: "Bring the code back into alignment with the project's principles, addressing findings
<numbers> from <audit file path>", followed by those findings verbatim.
~~~

#### Step 8: handoff and pickup skills

Replace `skills/handoff/SKILL.md` entirely:

~~~markdown
---
name: handoff
description: >
  Create a handoff document for a project so another Claude session can pick up
  where this one left off. Accepts free-form context or a path to a plan file.
  Use when the user says "hand off", "handoff", "create a handoff", or "I want
  to continue this in another session".
argument-hint: "[--project <name>] [context or path-to-plan]"
allowed-tools:
  - Read
  - Write
  - Bash(mkdir -p:*)
  - Bash(ls:*)
  - Bash(bash ${CLAUDE_PLUGIN_ROOT}/skills/scripts/plan-impl-config.sh:*)
  - Bash(date:*)
  - mcp__plannotator__plannotator
  - mcp__plannotator__plannotator_inbox
---

## Configuration

!`bash ${CLAUDE_PLUGIN_ROOT}/skills/scripts/plan-impl-config.sh`

Current UTC time: !`date -u +%Y-%m-%d-%H%M` (ISO: !`date -u +%Y-%m-%dT%H:%M:%SZ`)

If any line above is not command output, run those commands yourself. Use these values
everywhere below. Mention any `warning=` lines to the user once.

## Instructions

### Step 1: Parse arguments

Arguments: `$ARGUMENTS`

- If they start with `--project <name>`, the store is `~/.handoff/<name>/` and the rest is
  `<context>`. Use this to hand off into a different project directory.
- Otherwise the store is `~/.handoff/<project_key>/` and all of the arguments are `<context>`.

`<context>` may be empty: then build the handoff from this conversation.

### Step 2: Determine the context source

Check whether `<context>` looks like a file path (starts with `/`, `~`, `./`, or `../`, or ends
with `.md`):
- If it looks like a path and the file exists: read it and use it as the primary source.
- If it looks like a path but the file does not exist: warn the user ("Could not find file:
  <path>") and treat it as free-form text.
- Otherwise: treat it as free-form text, alongside what you know from this conversation.

### Step 3: Gather supplementary context

List `plans_dir` if it exists and note the most recent plan file. Do not read it unless the
context references it.

### Step 4: Derive the slug

From the context, derive a short 2-5 word kebab-case slug that captures the intent of this
handoff. Examples:
- "working on JWT auth refactor" -> `jwt-auth-refactor`
- A plan file titled "Handoff / Pickup Skills" -> `handoff-pickup-skills`
- "fixing the login bug" -> `login-bug-fix`

### Step 5: Synthesize the handoff document

Write a handoff document using this exact schema:

```markdown
# Handoff: <project name or repo basename>
Generated: <ISO time>
Repo: <repo_root>
Source: <"free-form text" | "conversation" | "path/to/file.md">

## Goal
One paragraph: what is this project trying to accomplish and why.
Be specific enough that a reader with no prior context understands
the objective and the motivation.

## Current state
What has been done. Key decisions made and why. Files changed or created.
If context is sparse, note that this section is based on limited information.

## Next steps
Ordered list of concrete actions the receiving session should take first.
Each item should be specific enough to act on without ambiguity.

## Key files
Absolute paths and one-line descriptions of the most important files.
Include any plan files, config files, or source files central to the work.

## Open questions / blockers
Anything unresolved that the next session needs to address.
If none, write "None identified."

## Context snippets
Short code, config, or command excerpts the next session will need immediately.
Omit if nothing specific is needed.
```

Fill every section. If information is unavailable for a section, say so explicitly rather than
leaving it empty.

### Step 6: Write the file

Run `mkdir -p <store>` and write the document to `<store>/<UTC time>-<slug>-handoff.md`.

### Step 7: Confirm

Print the absolute path of the written file and a one-sentence summary. Then read
`${CLAUDE_PLUGIN_ROOT}/skills/shared/REVIEW.md` and run its **Report** with kind "handoff",
thread `handoff: <slug>`, the handoff file, and that summary plus the pickup command
(`/plan-impl:pickup`, with `--project <name>` if one was given).
~~~

Replace `skills/pickup/SKILL.md` entirely:

~~~markdown
---
name: pickup
description: >
  Load the most recent handoff document for a project into the current session.
  Use when the user says "pick up", "pickup", "load handoff", "continue from
  handoff", or "what was I working on in <project>".
argument-hint: "[--project <name>]"
allowed-tools:
  - Read
  - Bash(ls:*)
  - Bash(bash ${CLAUDE_PLUGIN_ROOT}/skills/scripts/plan-impl-config.sh:*)
---

## Configuration

!`bash ${CLAUDE_PLUGIN_ROOT}/skills/scripts/plan-impl-config.sh`

If the block above is not command output, run that command yourself.

## Instructions

### Step 1: Find the handoff store

Arguments: `$ARGUMENTS`

- `--project <name>` (or a bare `<name>`): the store is `~/.handoff/<name>/`.
- No arguments: the store is `~/.handoff/<project_key>/`. If that does not exist, fall back to
  the legacy store `~/.handoff/<basename of repo_root>/` and tell the user you used it.

If no store exists, stop and tell the user: "No handoff found for this project. Create one with
`/plan-impl:handoff`."

### Step 2: Select the most recent handoff doc

List the store and select the lexicographically last `*-handoff.md` (the timestamp prefix makes
it the most recent). If there is none, stop and tell the user the store is empty.

### Step 3: Read and present it

Read the file. Present it in full, then a brief summary:
- the **Goal** in one sentence
- the **Next steps** list verbatim

If its `Repo:` line names a different directory than `repo_root`, say so: the user may want to
continue there instead.

### Step 4: Offer to continue

Ask: "Ready to continue? If yes, I'll start on step 1 of the next steps above."

Do not begin any implementation work until the user confirms.
~~~

#### Step 9: references, manifests, README

Replace `skills/references/TESTING_STRATEGY.md` entirely (renumbered; rule 4 generalized from the git-HEAD rule):

~~~markdown
# Testing Strategy

Guidelines when writing tests:

1. Prefer black box integration tests over unit tests. Integration tests give us more confidence
   per test, and allow for greater refactoring flexibility while remaining confident behavior is
   the same.
2. Mocks are ok to use for external systems, but if we're using "too many" it is a smell. Prefer
   real processes at the boundaries, falling back to manually "mocked" implementations (e.g. a
   custom HttpHandler) and finally to mocking libraries as a last resort.
3. Assertions should be as specific as possible. Think through whether an assertion may be a
   "false positive", i.e. that it passes when it should have failed because it was overly broad.
4. Test helpers that change shared state (working directory, git HEAD, environment variables,
   global configuration) must document the state they leave behind. When a test depends on that
   state, set it in the test body, where the intent is visible, rather than relying on a helper's
   side effect.
~~~

`.claude-plugin/plugin.json`: delete the `"version": "1.0.0",` line; set `"description"` to
`"Structured plan → implement → verify workflow skills for Claude Code, reviewed through Plannotator"`.

`.claude-plugin/marketplace.json`: in `plugins[0]`, delete `"version": "1.0.0",`; set its
`"description"` to `"Structured plan, implement, and verify workflow for Claude Code. Design-first development with TDD execution, adversarial verification, philosophy audits, and Plannotator reviews."`.
Leave `metadata.version` (the marketplace's own version) alone.

Replace `README.md` entirely. Section changes from the current README:

| Section | Change |
|---|---|
| Intro | Mentions Plannotator |
| Requirements | **New**: Plannotator, `plannotator inbox` once |
| Installation | Adds the no-pinned-version policy and how to refresh a stale install |
| Local development | 4-step symlink and JSON editing replaced by `claude --plugin-dir`, `/reload-plugins`, `claude plugin validate`, running the test suites |
| Skills | process-feedback removed (with a note), philosophize added, new invocations |
| Workflow | Rewritten around Inbox gates, Feedback Log and `Status:`; new "Auditing for drift"; handoff uses `--project` |
| The plans directory | Adds verify and audit files; "latest plan" rule; source-control section no longer mentions process-feedback |
| Configuring the plans directory | Becomes **Configuration**: both files, `key=value` grammar, the three keys, an example, how to inspect resolution, upgrade notes |
| Reference documents | Override via `references_dir`; "anywhere in your project" removed |
| The `~/.handoff/` store | Keyed by project key; `--project`; legacy stores still found; "Known limitation: basename collisions" removed |

~~~markdown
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

`<project-key>` is the repo's absolute path with every `/` replaced by `_`:

```bash
git -C /path/to/repo rev-parse --show-toplevel | tr '/' '_'
```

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
~~~

#### Step 10: code comments

The header comments in the three new scripts (above) are the only code comments. They document the
sources and precedence, the output contract, and the "never fails" rule.

#### Step 11: verification

1. `for t in skills/scripts/*.test.sh; do bash "$t" || exit 1; done`: all suites pass.
2. `claude plugin validate .`: passes (an icon warning is acceptable).
3. Smoke test in a fresh `claude --plugin-dir /Users/eoin/workspace/plan-impl-skills` session, in a scratch git repo:
   - `/plan-impl:plan add a hello script`: a plan appears with `Status: draft`, and an Inbox message arrives in thread `<slug>` with the plan attached and an Approve question.
   - Answer Approve: Claude sets `Status: approved` and starts implement Phase A on its own.
   - Approve the implementation detail: Phase B runs, then verify runs in a subagent, writes `*-verify.md` and reports to the same thread.
   - Set `review=annotate` in the scratch repo's per-project file and repeat the first step: a Plannotator annotate gate opens instead.
   - `/plan-impl:philosophize`: no argument on the scratch repo's default branch gives `scope=ask`; `whole` writes an audit and reports.
   - `/plan-impl:handoff testing the smoke run`, then `/plan-impl:pickup` in a new session: it loads the same file.
4. After pushing: `claude plugin update plan-impl@plan-impl-skills` and confirm with `claude plugin list` that the cached 1.0.0 copy is gone or no longer loaded (Decision 4).

### Tests

`plan-impl-config.test.sh` (26 assertions). The 7 cases from `find-plans-dir.test.sh` are carried over, marked *:
- no config files gives defaults (plans_dir *, review, reference, project_key, no warnings)
- global plans_dir expands ~ and <project> *
- per-project relative plans_dir wins over global *
- per-project absolute plans_dir *
- empty per-project value falls through *
- whitespace-only global value falls through to default *
- non-git dir falls back to pwd *
- legacy per-project bare line is plans_dir
- legacy ~/.plan-impl/plans-dir honored when config has no plans_dir
- config plans_dir beats legacy plans-dir file *(new, beyond the high-level list)*
- relative paths resolve against repo root when run from a subdirectory
- comments, blank lines and whitespace ignored; last value wins
- review=annotate honored
- references_dir doc present is used
- references_dir missing doc falls back to plugin default
- missing references_dir warns *(new)*
- invalid review value defaults to inbox / warns
- unknown key warns *(new)*
- legacy philosophy dir is not used implicitly / emits a warning
- all printed paths are absolute

`find-plan.test.sh` (10 assertions): missing plans dir prints empty values; latest pair chosen by timestamp prefix, not mtime (slug, high_level, impl with a different timestamp); verify and philosophy-audit files are ignored; slug argument selects matching pair; high-level without impl prints empty impl; slug that prefixes another slug matches exactly *(new)*; path to impl file finds its high-level sibling.

`resolve-scope.test.sh` (13 assertions): default branch falls back to main without origin/HEAD, so a clean main asks; no argument on dirty default branch is diff *(new)*; diff scope lists uncommitted and untracked files; diff scope base is HEAD; no argument on feature branch is branch; branch scope uses merge-base with default branch; branch scope includes committed and uncommitted changes; branch scope with explicit base; branch scope with unknown base reports error *(new)*; whole scope lists tracked files only; path scope expands glob relative to repo root; path scope accepts a directory *(new)*; outside a git repo reports error *(new)*.

Removed: none. `find-reference.sh` had no tests.

### Documentation

README: Step 9. `docs/superpowers/specs/2026-06-30-configurable-plans-dir-design.md`: unchanged (historical). No CHANGELOG exists; none added.

### Open questions

None blocking. For your information: `~/.gitignore_global` ignores `_plans/`, so in your own repos plans are never committed even though the README recommends committing them. If that's deliberate, consider `plans_dir=~/plans/<project>` in `~/.plan-impl/config` so plans live outside repos explicitly.
