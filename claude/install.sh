#!/usr/bin/env bash
# ~/.claude mezcla configuracion con estado. Se symlinkea por archivo o
# por carpeta de config, nunca la carpeta entera.
set -euo pipefail
: "${DOTFILES:=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
# shellcheck source=../lib.sh
source "$DOTFILES/lib.sh"

ensure_dir "$HOME/.claude"
for f in CLAUDE.md settings.json keybindings.json agents commands output-styles themes mcp sounds; do
  [ -e "$DOTFILES/claude/$f" ] || continue
  link "claude/$f" "$HOME/.claude/$f"
done

ensure_dir "$HOME/.claude/skills"
for skill in "$DOTFILES/claude/skills"/*; do
  [ -e "$skill" ] || continue
  link "$skill" "$HOME/.claude/skills/$(basename "$skill")"
done

if [ -f "$DOTFILES/claude/agent-skill-links.txt" ]; then
  while IFS= read -r name; do
    [ -z "$name" ] && continue
    link "$HOME/.agents/skills/$name" "$HOME/.claude/skills/$name"
  done < "$DOTFILES/claude/agent-skill-links.txt"
fi
