#!/usr/bin/env bash
# cli-config, rules y agents.
# Los skills salen de claude/skills: una sola copia. La lista esta en
# skill-links.txt.
# mcp.json no se linkea: el archivo vivo tiene el header de Render.
# hooks.json lo reescribe Orca.
set -euo pipefail
: "${DOTFILES:=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
# shellcheck source=../lib.sh
source "$DOTFILES/lib.sh"

ensure_dir "$HOME/.cursor"
link cursor/cli-config.json "$HOME/.cursor/cli-config.json"
link cursor/rules "$HOME/.cursor/rules"
link cursor/agents "$HOME/.cursor/agents"

ensure_dir "$HOME/.cursor/skills"
while IFS= read -r name; do
  [ -z "$name" ] && continue
  link "$DOTFILES/claude/skills/$name" "$HOME/.cursor/skills/$name"
done < "$DOTFILES/cursor/skill-links.txt"
