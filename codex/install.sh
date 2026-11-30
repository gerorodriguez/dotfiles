#!/usr/bin/env bash
# Codex guarda skills de sistema en ~/.codex/skills/.system, asi que la
# carpeta no se puede reemplazar entera. Cada skill propia se symlinkea.
# Una skill nueva pide correr install.sh para que Codex la vea.
set -euo pipefail
: "${DOTFILES:=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
# shellcheck source=../lib.sh
source "$DOTFILES/lib.sh"

ensure_dir "$HOME/.codex/skills"
for skill in "$DOTFILES/agents/skills"/*; do
  [ -e "$skill" ] || [ -L "$skill" ] || continue
  name="$(basename "$skill")"
  [ "$name" = "synced" ] && continue
  link "$skill" "$HOME/.codex/skills/$name"
done
