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

# Una sola carpeta de skills: ~/.agents/skills. Claude escribe plugins en
# skills/synced, asi que ese directorio vive fuera del repo y se engancha
# adentro antes de reemplazar ~/.claude/skills por el symlink.
sync_dst="$HOME/.local/share/claude-skills-synced"
repo_synced="$DOTFILES/agents/skills/synced"
if [ -d "$HOME/.claude/skills/synced" ] && [ ! -L "$HOME/.claude/skills/synced" ]; then
  if [ -e "$sync_dst" ]; then
    _conflicto "$(_tilde "$sync_dst") ya existe; no muevo synced"
  elif [ "$DRY_RUN" = 1 ]; then
    _log creado "moveria ~/.claude/skills/synced a $(_tilde "$sync_dst")"
  else
    mkdir -p "$(dirname "$sync_dst")"
    mv "$HOME/.claude/skills/synced" "$sync_dst"
    _log creado "$(_tilde "$sync_dst") (plugins de Claude)"
  fi
fi
if [ ! -e "$repo_synced" ]; then
  ensure_dir "$sync_dst"
  if [ "$DRY_RUN" = 1 ]; then
    _log creado "$(_tilde "$repo_synced") -> $(_tilde "$sync_dst")"
  else
    ln -s "$sync_dst" "$repo_synced"
    _log creado "$(_tilde "$repo_synced") -> $(_tilde "$sync_dst")"
  fi
fi
link "$DOTFILES/agents/skills" "$HOME/.claude/skills"
