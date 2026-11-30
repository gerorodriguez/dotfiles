#!/usr/bin/env bash
# cli-config, rules y agents.
# Los skills son ~/.agents/skills. No hay copia ni lista de nombres.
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

# La carpeta entera. Una skill nueva en ~/.agents/skills aparece aca sola.
link "$DOTFILES/agents/skills" "$HOME/.cursor/skills"
