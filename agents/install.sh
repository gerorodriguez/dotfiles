#!/usr/bin/env bash
# Skills compartidos entre Claude Code y el resto de los agentes.
set -euo pipefail
: "${DOTFILES:=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
# shellcheck source=../lib.sh
source "$DOTFILES/lib.sh"

ensure_dir "$HOME/.agents"
link agents/skills "$HOME/.agents/skills"
link agents/skill-lock.json "$HOME/.agents/.skill-lock.json"
