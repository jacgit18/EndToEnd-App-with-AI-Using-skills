#!/usr/bin/env bash
#
# commit.sh — commit with explicit-pathspec staging, a sanity pass and an optional trailer.
#
#   scripts/git/commit.sh -m "Subject line" [-m "body paragraph" ...] \
#       [--] <pathspec> [<pathspec> ...]
#
# What it does, in order:
#   1. Stages exactly the pathspecs you name — never a blanket `git add -A`
#      (a habit worth keeping in any repo). Aborts if `git add` fails, and if the
#      index already holds files outside the named paths (a plain `git commit`
#      would sweep them in).
#   2. Runs a sanity pass over the staged set: refuses on .env files, obvious
#      key/cert files (`.env.example`/`.sample`/`.template` are allowed), files
#      larger than 1 MiB (override with ALLOW_BIG=1), and staged merge-conflict
#      markers (an opening `<<<<<<<` and a closing `>>>>>>>` line — a bare
#      `=======` is ordinary markdown).
#   3. Appends a trailer unless a -m already carries it. The trailer resolves
#      as: the COMMIT_TRAILER env var if set (empty = append nothing), else
#      `git config commit-helper.trailer` if that key exists (empty = none).
#      If NEITHER is set, it looks at the repo's recent history for a
#      Co-Authored-By line with a <noreply@…> address (a bot/AI trailer); if it
#      finds one it saves it to the git-config key once, prints what it set,
#      and uses it. If history has none, NO trailer is appended — nothing is
#      invented for a repo that doesn't already use one. To set one:
#      `git config commit-helper.trailer "Co-Authored-By: Name <email>"`
#      (or "" to stop appending one).
#   4. Prints `git diff --cached --stat` and the assembled message, then commits.
#
# It does NOT push and does NOT open PRs. Use scripts/git/push.sh to push.

set -uo pipefail

top="$(git rev-parse --show-toplevel 2>/dev/null)" || { echo "commit.sh: not a git repo" >&2; exit 1; }
cd "$top" || exit 1

resolve_trailer() {
  # 1. Ephemeral override — COMMIT_TRAILER set (even to empty) wins, no config touched.
  if [ "${COMMIT_TRAILER+set}" = set ]; then
    printf '%s' "$COMMIT_TRAILER"
    return
  fi
  # 2. An existing git-config key (any scope) — empty value means "deliberately none".
  if git config --get commit-helper.trailer >/dev/null 2>&1; then
    git config --get commit-helper.trailer
    return
  fi
  # 3. Unconfigured — seed the key once, visibly. Prefer the Co-Authored-By line
  #    the repo's own recent history uses — but only a <noreply@…> (bot/AI) line,
  #    so a human collaborator's trailer is never adopted as the permanent default.
  #    Nothing in history -> no trailer, and nothing is written to config.
  local seed
  seed="$(git log -30 --pretty=%B 2>/dev/null \
          | grep -iE '^Co-authored-by: .+ <noreply@[^>]+>$' \
          | sort | uniq -c | sort -rn | head -1 \
          | sed -E 's/^ *[0-9]+ +//')"
  [ -n "$seed" ] || return 0
  if git config --local commit-helper.trailer "$seed" 2>/dev/null; then
    echo "commit.sh: initialised  commit-helper.trailer = \"$seed\"" >&2
    echo "commit.sh:   change:  git config commit-helper.trailer \"…\"   ( \"\" = append no trailer )" >&2
  fi
  printf '%s' "$seed"
}

TRAILER="$(resolve_trailer)"

msgs=()
paths=()
while [ $# -gt 0 ]; do
  case "$1" in
    -m)
      shift
      [ $# -gt 0 ] || { echo "commit.sh: -m needs an argument" >&2; exit 2; }
      msgs+=("$1"); shift ;;
    --)
      shift
      while [ $# -gt 0 ]; do paths+=("$1"); shift; done ;;
    -*)
      echo "commit.sh: unknown flag: $1" >&2; exit 2 ;;
    *)
      paths+=("$1"); shift ;;
  esac
done

[ "${#msgs[@]}" -gt 0 ]  || { echo "commit.sh: need at least one -m \"message\"" >&2; exit 2; }
[ "${#paths[@]}" -gt 0 ] || { echo "commit.sh: name at least one pathspec (never blanket-add)" >&2; exit 2; }

# Whole-tree pathspecs would stage everything — the blanket add this script exists to prevent.
for p in "${paths[@]}"; do
  case "$p" in
    .|./|./.|..|../*|:|:/|:/.|:\(*\)|:\(*\).|\*|\*\*|./\*|:/\*|:\(glob\)\*\*)
      echo "commit.sh: refusing whole-tree pathspec '$p' — name the files or directories explicitly." >&2
      exit 2 ;;
  esac
  if [ -d "$p" ] && [ "$(cd "$p" 2>/dev/null && pwd -P)" = "$(pwd -P)" ]; then
    echo "commit.sh: refusing whole-tree pathspec '$p' — name the files or directories explicitly." >&2
    exit 2
  fi
done

# 1. Stage the named pathspecs. -A so a deleted path can be committed; the pathspec
#    still limits it to exactly the named paths.
#    A path already removed from both disk and index (`git rm`) makes git add fail, so
#    that case is accepted when HEAD still has the path.
for p in "${paths[@]}"; do
  if ! git add -A -- "$p" 2>/dev/null; then
    if [ ! -e "$p" ] && [ -n "$(git ls-tree -r --name-only HEAD -- "$p" 2>/dev/null)" ]; then
      git rm -r -q --cached --ignore-unmatch -- "$p" || exit 1
    else
      git add -A -- "$p"   # re-run to show git's own error
      echo "commit.sh: git add failed for the named paths — nothing committed." >&2
      exit 1
    fi
  fi
done

# Nothing staged? Stop.
if git diff --cached --quiet; then
  echo "commit.sh: nothing staged after add — aborting." >&2
  exit 1
fi

# A merge in progress stages everything it auto-merged, so those files are part of
# the merge commit by design: skip the outside-paths check, but refuse while any
# path is still unmerged (named paths were just staged, which resolves them).
merging=0
if git rev-parse -q --verify MERGE_HEAD >/dev/null 2>&1; then
  merging=1
  unmerged="$(git ls-files -u | cut -f2 | sort -u)"
  if [ -n "$unmerged" ]; then
    echo "commit.sh: merge in progress, still unresolved:" >&2
    printf '%s\n' "$unmerged" | sed 's/^/  /' >&2
    echo "commit.sh: resolve and name them, then retry." >&2
    exit 1
  fi
  echo "commit.sh: completing the in-progress merge (auto-merged files ride along)." >&2
fi

# Refuse if the index holds anything outside the named paths: `git commit`
# takes the whole index, so files staged earlier would ride along silently.
outside=""
if [ "$merging" = 0 ]; then
  outside="$(comm -23 \
    <(git diff --cached --name-only | sort) \
    <(git diff --cached --name-only -- "${paths[@]}" | sort))"
fi
if [ -n "$outside" ]; then
  echo "commit.sh: the index already holds files outside the named paths:" >&2
  printf '%s\n' "$outside" | sed 's/^/  /' >&2
  echo "commit.sh: unstage them (git restore --staged <file>) or name them too, then retry." >&2
  exit 1
fi

# 2. Sanity pass over the staged set. Content checks read the staged blob (what
#    will actually be committed), not the working-tree copy. Each check is one git
#    pass over the whole set: a process per file took many minutes on a large one.
problems=""
# Names: NUL-delimited so spaces, quotes and non-ASCII are seen exactly.
while IFS= read -r -d '' f; do
  case "$f" in
    .env.example|*/.env.example|.env.sample|*/.env.sample|.env.template|*/.env.template) ;;
    .env|*/.env|.env.*|*/.env.*)              problems="${problems}  env file staged: ${f}"$'\n' ;;
    *id_rsa|*id_ed25519|*id_ecdsa|*id_dsa|*.pem|*.p12|*.pfx|*.p8|*.key|*credentials.json)
                                              problems="${problems}  key/cert staged: ${f}"$'\n' ;;
  esac
done < <(git diff --cached --name-only -z)

# Sizes: every staged blob through a single cat-file (deletions have none).
if [ "${ALLOW_BIG:-0}" != "1" ]; then
  while read -r sz f; do
    problems="${problems}  large file >1MiB staged: ${f} (${sz} bytes) — set ALLOW_BIG=1 to allow"$'\n'
  done < <(
    git diff --cached --raw -z --no-abbrev --no-renames --diff-filter=d \
      | while IFS= read -r -d '' meta && IFS= read -r -d '' f; do
          read -r _ _ _ oid _ <<<"$meta"
          printf '%s %s\n' "$oid" "${f//$'\n'/?}"
        done \
      | git cat-file --batch-check='%(objecttype) %(objectsize) %(rest)' \
      | awk '$1 == "blob" && $2 + 0 > 1048576 { sub(/^blob /, ""); print }'
  )
fi

# Conflict markers: a conflict needs both an opening and a closing marker; a bare
# `=======` is ordinary markdown/rst. -I skips binary files. The grep covers the
# whole index, so each hit is then checked for being part of this commit.
while IFS= read -r -d '' f; do
  git --literal-pathspecs diff --cached --quiet -- "$f" \
    || problems="${problems}  merge-conflict markers in: ${f}"$'\n'
done < <(git grep --cached -I -z -l --all-match -E \
           -e '^<<<<<<<([[:space:]]|$)' -e '^>>>>>>>([[:space:]]|$)')

if [ -n "$problems" ]; then
  echo "commit.sh: pre-commit checks flagged the staged set:" >&2
  printf '%s' "$problems" >&2
  echo "commit.sh: fix or unstage, then retry." >&2
  exit 1
fi

# 3. Assemble -m args, appending the trailer if set and not already present.
commit_args=()
for m in "${msgs[@]}"; do commit_args+=(-m "$m"); done
add_trailer=0
if [ -n "$TRAILER" ] && ! printf '%s\n' "${msgs[@]}" | grep -qF -- "$TRAILER"; then
  add_trailer=1
  commit_args+=(-m "$TRAILER")
fi

# 4. Show, then commit.
echo "── staged ─────────────────────────────"
git diff --cached --stat
echo "── message ────────────────────────────"
for m in "${msgs[@]}"; do printf '%s\n\n' "$m"; done
[ "$add_trailer" = 1 ] && printf '%s\n' "$TRAILER"
echo "───────────────────────────────────────"
git commit "${commit_args[@]}"
