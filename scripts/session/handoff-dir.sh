#!/usr/bin/env bash
# Where handoff notes live for a project, besides its own .claude/handoffs/.
#
# A note in .claude/handoffs/ can be lost: the app refuses the write in a session that only
# shares its folder, and a worktree's copy goes when the worktree is removed. The fallback is
# the project's handoffs/ folder in the docs vault.
#
#   handoff-dir.sh [project-dir]                print the vault handoffs folder (exit 1: no vault)
#   handoff-dir.sh --is-worktree [project-dir]  exit 0 in a linked git worktree
#   handoff-dir.sh --list [project-dir]         newest handoff-*.md from every place, newest first,
#                                               leaving out notes whose Status says they are over
#
# HANDOFF_VAULT: the folder holding one folder per project.
set -u

mode=dir
case "${1:-}" in
  --list) mode=list; shift ;;
  --is-worktree) mode=worktree; shift ;;
esac
project="${1:-${CLAUDE_PROJECT_DIR:-$PWD}}"
# A subfolder means the same project: notes sit at the top of its tree.
top="$(git -C "$project" rev-parse --show-toplevel 2>/dev/null || true)"
[ -n "$top" ] && project="$top"
vault="${HANDOFF_VAULT:-$HOME/Videos/DevHiveMind/Projects}"

common="$(git -C "$project" rev-parse --path-format=absolute --git-common-dir 2>/dev/null || true)"
gitdir="$(git -C "$project" rev-parse --path-format=absolute --git-dir 2>/dev/null || true)"
linked=0; main="$project"
if [ -n "$common" ] && [ "$gitdir" != "$common" ]; then
  linked=1
  [ "${common##*/}" = ".git" ] && main="${common%/.git}"
fi

[ "$mode" = worktree ] && { [ "$linked" = 1 ]; exit; }

# Vault folders are matched ignoring case, "-" and "_" (checkout FIndash -> vault Fin-Dash).
norm() { printf '%s' "$1" | tr '[:upper:]' '[:lower:]' | tr -d '_-'; }
vault_dir=""
if [ -d "$vault" ]; then
  name="$(basename "$main")"; match="$name"
  for d in "$vault"/*/; do
    [ -d "$d" ] || continue
    [ "$(norm "$(basename "$d")")" = "$(norm "$name")" ] && { match="$(basename "$d")"; break; }
  done
  vault_dir="$vault/$match/handoffs"
fi

if [ "$mode" = dir ]; then
  [ -n "$vault_dir" ] || exit 1
  printf '%s\n' "$vault_dir"
  exit 0
fi

shopt -s nullglob
files=("$project"/.claude/handoffs/handoff-*.md)
[ "$main" -ef "$project" ] || files+=("$main"/.claude/handoffs/handoff-*.md)
[ -n "$vault_dir" ] && files+=("$vault_dir"/handoff-*.md)
[ "${#files[@]}" -gt 0 ] || exit 0

# A note whose properties block says it is over is not one to resume.
over() {
  awk 'NR==1 { if ($0 != "---") exit 1; next }
       $0 == "---" { exit 1 }
       tolower($0) ~ /^status:[ \t]*["\047]?(finished|closed|superseded|reference)/ { found=1; exit }
       END { exit !found }' "$1"
}
ls -t -- "${files[@]}" | while IFS= read -r f; do over "$f" || printf '%s\n' "$f"; done
exit 0
