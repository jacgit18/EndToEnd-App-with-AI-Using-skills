#!/usr/bin/env bash
# PR kit installer: warns when a kept CLAUDE.md pull request rule does not open drafts.
. "$(dirname "$0")/lib.sh"

INSTALL="$REPO/.claude/skills/commit-and-push/pr-kit/install.sh"

# install_with <rule line>  -> run the installer on a fresh repo whose CLAUDE.md holds that line
install_with() {
  rm -rf "$T/r"; mkrepo "$T/r"
  printf 'scripts/pr-body.mjs: %s\n' "$1" > "$T/r/CLAUDE.md"
  run bash "$INSTALL" "$T/r"
  assert_status "$RC" 0; assert_contains "$OUT" "kept     CLAUDE.md"
}

t_draft_warning() {
  local rule
  for rule in '`gh pr create --body-file body.md`' \
              '`gh pr create --draft=false --body-file body.md`' \
              '`gh pr create --body-file body.md` (never use --draft)'; do
    install_with "$rule"; assert_contains "$OUT" "does not say" "warns for: $rule"
  done
  for rule in '`gh pr create --draft --body-file body.md`' \
              '`gh pr create --title t --draft`' \
              'gh pr create --draft'; do
    install_with "$rule"; assert_not_contains "$OUT" "does not say" "quiet for: $rule"
  done
}
case_ "install.sh: warns on a kept rule that does not open drafts" t_draft_warning

finish
