#!/usr/bin/env bash
# UserPromptSubmit hook — arm a session handoff once context crosses a ratio of
#   the model's context window.
#
# Reads the conversation transcript (path handed in on stdin), estimates how many
# tokens the last assistant turn carried, and — the first time that estimate
# reaches HANDOFF_RATIO * CONTEXT_LIMIT — prints an instruction block. On a
# UserPromptSubmit hook that stdout is added to the turn's context, so Claude
# sees it and runs the `session-handoff` skill before doing anything else.
#
# Defensive by design, like log-skill.sh / log-prompt.sh: needs jq, always exits
# 0, never blocks the prompt, only touches its own flag file. Fires at most once
# per session (delete the flag to re-arm).
#
# Tunables (export in the shell, or add an "env" block to .claude/settings.json):
#   CONTEXT_LIMIT   full context window in tokens   (default 200000;
#                   set 1000000 on the 1M-context beta, or ~140000 to track the
#                   figure the CLI shows, which counts down to auto-compact)
#   HANDOFF_RATIO   fraction of that to fire at      (default 0.60)
set -u

command -v jq >/dev/null 2>&1 || exit 0

PROJECT_DIR="${CLAUDE_PROJECT_DIR:-$PWD}"
STATE_DIR="$PROJECT_DIR/.claude/_Prompts/logs"   # already gitignored

# Global mode (CONTEXT_WATCH_GLOBAL=1, set by the user-level hook in ~/.claude/settings.json),
# same pattern as log-skill.sh: defer to a project that wires this hook itself, and keep the
# once-per-session flag in CONTEXT_WATCH_STATE_DIR so no other repo gets a stray log folder.
# Handoffs still go to <that project>/.claude/handoffs/, or its vault folder (see below).
if [ "${CONTEXT_WATCH_GLOBAL:-}" = "1" ]; then
  [ -x "$PROJECT_DIR/scripts/hooks/context-watch.sh" ] && exit 0
  [ -n "${CONTEXT_WATCH_STATE_DIR:-}" ] || exit 0
  STATE_DIR="$CONTEXT_WATCH_STATE_DIR"
fi

limit="${CONTEXT_LIMIT:-200000}"
ratio="${HANDOFF_RATIO:-0.60}"

payload="$(cat)"
[ -n "$payload" ] || exit 0

transcript="$(printf '%s' "$payload" | jq -r '.transcript_path // empty' 2>/dev/null)"
[ -n "$transcript" ] && [ -f "$transcript" ] || exit 0

sid="$(printf '%s' "$payload" | jq -r '.session_id // empty' 2>/dev/null)"
sid_short="${sid:0:8}"
[ -n "$sid_short" ] || sid_short="????????"

# Tokens live on each assistant line's .message.usage. Stream the file (no -s so a
# long transcript isn't slurped whole), emit one running-total per assistant turn,
# keep the last — that's the current context size.
# When a turn made several model calls (e.g. around an advisor call), the top-level
# counts are their SUM, about double the real context. So when .iterations lists
# them, take the last "message" entry; advisor entries are another model's context.
# All-zero lines are placeholders, not a context size, so they are skipped.
# A compact_boundary line prints an empty line: sizes from before it no longer apply.
used="$(jq -R -r 'fromjson? | select(type=="object")
        | if .type=="system" and .subtype=="compact_boundary" then ""
          else select(.type=="assistant" and (.message.usage | type)=="object")
        | .message.usage
        | (([.iterations | arrays | .[] | objects | select(.type == "message")] | last) // .)
        | ((.input_tokens // 0)
           + (.cache_read_input_tokens // 0)
           + (.cache_creation_input_tokens // 0))
        | select(. > 0)
          end' \
        "$transcript" 2>/dev/null | tail -n1)"

case "$used" in
  ''|*[!0-9]*) exit 0 ;;
esac

threshold="$(awk -v l="$limit" -v r="$ratio" 'BEGIN{printf "%d", l * r}')"
[ "$threshold" -gt 0 ] 2>/dev/null || exit 0
[ "$used" -ge "$threshold" ] || exit 0

mkdir -p "$STATE_DIR" 2>/dev/null || exit 0
flag="$STATE_DIR/.handoff-armed-${sid_short}"
[ -f "$flag" ] && exit 0
: > "$flag" 2>/dev/null || true

pct="$(awk -v u="$used" -v l="$limit" 'BEGIN{printf "%d", (u * 100) / l}')"
stamp="$(date +%Y-%m-%d)"

if [ -x "$PROJECT_DIR/scripts/session/resume.sh" ]; then
  resume_line="tell them to run  scripts/session/resume.sh  in a new terminal to continue in a fresh session"
else
  resume_line="tell them to start a new session and paste the handoff file's path to continue"
fi

# Where to write. A shared-folder session is refused .claude/, and a worktree's .claude/ is
# removed with it, so name the vault folder too (scripts/session/handoff-dir.sh).
name="handoff-<short-task-name>-${stamp}.md"
write_lines="  - write the handoff to .claude/handoffs/${name}"
helper="$(dirname "$(readlink -f "$0")")/../session/handoff-dir.sh"
if [ -x "$helper" ] && vault_dir="$("$helper" "$PROJECT_DIR")"; then
  if "$helper" --is-worktree "$PROJECT_DIR"; then
    write_lines="  - this is a git worktree, whose .claude/ goes with it: write the handoff to ${vault_dir}/${name}"
  else
    write_lines="${write_lines}
  - if that write is refused, write it to ${vault_dir}/${name} instead (do not write .claude/ another way)"
  fi
  write_lines="${write_lines}
  - a note in the vault starts with the properties block copied from a sibling note (or one in another project's handoffs/)"
elif [ -x "$helper" ] && "$helper" --is-worktree "$PROJECT_DIR"; then
  write_lines="${write_lines}
  - this is a git worktree and no vault was found: tell the user the note goes when the worktree is removed"
fi

cat <<EOF
[context-watch] Estimated context ~${used}/${limit} tokens (~${pct}%), at or past the ${ratio} handoff threshold.
Before responding to this prompt, run the \`session-handoff\` skill:
${write_lines}
  - check the file exists; if nothing could be saved, say so and give the note in chat
  - present it to the user, with its full path
  - ${resume_line}
Then address the user's prompt as normal. (This fires once per session.)
EOF
exit 0
