#!/usr/bin/env bash
# Helpers para los install.sh de cada carpeta. Hacer source, no ejecutar.
#
#   link <origen> <destino>     symlink idempotente
#   ensure_dir <ruta>           mkdir -p
#   summary                     totales; sale 1 si hubo conflictos
#
# Variables:
#   DOTFILES   raiz del repo
#   DRY_RUN=1  no toca nada
#   ADOPT=1    si el destino estorba, lo mueve a <destino>.pre-dotfiles
#
# Antes de adoptar un directorio, .env y node_modules se mueven al origen
# (estan en .gitignore) para que el symlink los siga viendo.

[ -n "${DOTFILES_LIB:-}" ] && return 0
DOTFILES_LIB=1

: "${DOTFILES:=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)}"
: "${DRY_RUN:=0}"
: "${ADOPT:=0}"

_n_creados=0
_n_ok=0
_n_conflictos=0

if [ -t 1 ]; then
  _c_creado=$'\e[32m'; _c_ok=$'\e[90m'; _c_conflicto=$'\e[33m'; _c_off=$'\e[0m'
else
  _c_creado=''; _c_ok=''; _c_conflicto=''; _c_off=''
fi

_tilde() { printf '%s' "${1/#$HOME/\~}"; }

_log() {
  local estado="$1" texto="$2" color
  case "$estado" in
    creado) color="$_c_creado" ;;
    ok)     color="$_c_ok" ;;
    *)      color="$_c_conflicto" ;;
  esac
  printf '  %s%-10s%s %s\n' "$color" "$estado" "$_c_off" "$texto"
}

_conflicto() {
  _log conflicto "$1"
  _n_conflictos=$((_n_conflictos + 1))
}

ensure_dir() {
  local d="$1"
  if [ -d "$d" ]; then
    return 0
  fi
  if [ -e "$d" ] || [ -L "$d" ]; then
    _conflicto "$(_tilde "$d") existe y no es carpeta"
    return 0
  fi
  [ "$DRY_RUN" = 1 ] || mkdir -p "$d"
  _log creado "$(_tilde "$d")/"
  _n_creados=$((_n_creados + 1))
}

_preserve_untracked() {
  local src="$1" dst="$2" name
  [ "$ADOPT" = 1 ] || return 0
  [ -d "$dst" ] && [ ! -L "$dst" ] || return 0
  [ -d "$src" ] || return 0
  for name in .env .env.local node_modules; do
    if [ ! -e "$dst/$name" ] && [ ! -L "$dst/$name" ]; then
      continue
    fi
    if [ -e "$src/$name" ] || [ -L "$src/$name" ]; then
      _conflicto "$(_tilde "$dst/$name") ya existe tambien en el repo; no se mueve"
      continue
    fi
    if [ "$DRY_RUN" = 1 ]; then
      _log creado "preservaria $(_tilde "$dst/$name") en el repo (gitignored)"
    else
      mv "$dst/$name" "$src/$name"
      _log creado "preservado $(_tilde "$src/$name") (gitignored)"
    fi
    _n_creados=$((_n_creados + 1))
  done
}

# Los backups de una carpeta skills/ no pueden quedar ahi: Claude y Cursor
# cargan cada subdirectorio como un skill.
_backup_dest() {
  local dst="$1"
  case "$dst" in
    */skills/*)
      local rel="${dst#"$HOME/"}"
      rel="${rel//\//__}"
      printf '%s\n' "$HOME/.local/share/dotfiles-pre/$rel"
      ;;
    *)
      printf '%s\n' "$dst.pre-dotfiles"
      ;;
  esac
}

link() {
  local src="$1" dst="$2" backup
  [ "${src#/}" = "$src" ] && src="$DOTFILES/$src"

  if [ ! -e "$src" ] && [ ! -L "$src" ]; then
    _conflicto "$(_tilde "$dst"): falta el origen $(_tilde "$src")"
    return 0
  fi

  if [ -L "$dst" ] && [ "$(readlink -f "$dst")" = "$(readlink -f "$src")" ]; then
    _log ok "$(_tilde "$dst")"
    _n_ok=$((_n_ok + 1))
    return 0
  fi

  if [ -e "$dst" ] || [ -L "$dst" ]; then
    if [ "$ADOPT" != 1 ]; then
      _conflicto "$(_tilde "$dst") ya existe y no apunta al repo; mira --adopt"
      return 0
    fi
    _preserve_untracked "$src" "$dst"
    backup="$(_backup_dest "$dst")"
    if [ "$DRY_RUN" = 1 ]; then
      _log creado "$(_tilde "$backup") (lo que estaba)"
    else
      mkdir -p "$(dirname "$backup")"
      mv "$dst" "$backup"
      _log creado "$(_tilde "$backup") (lo que estaba)"
    fi
    _n_creados=$((_n_creados + 1))
  fi

  ensure_dir "$(dirname "$dst")"
  if [ "$DRY_RUN" = 1 ]; then
    _log creado "$(_tilde "$dst") -> $(_tilde "$src")"
  else
    ln -s "$src" "$dst"
    _log creado "$(_tilde "$dst") -> $(_tilde "$src")"
  fi
  _n_creados=$((_n_creados + 1))
}

summary() {
  printf '\ncreados %s   ok %s   conflictos %s\n' "$_n_creados" "$_n_ok" "$_n_conflictos"
  [ "$_n_conflictos" -eq 0 ]
}

if [ -z "${DOTFILES_ORCHESTRATED:-}" ]; then
  trap '_rc=$?; summary || _rc=1; exit $_rc' EXIT
fi
