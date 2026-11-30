#!/usr/bin/env bash
# cli-config, rules, agents y skills propios.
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
for skill in "$DOTFILES/cursor/skills"/*; do
  [ -e "$skill" ] || continue
  link "$skill" "$HOME/.cursor/skills/$(basename "$skill")"
done
