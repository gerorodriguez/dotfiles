#!/usr/bin/env bash
# Solo config.yml. hosts.yml queda en la maquina: ahi vive el token de gh.
set -euo pipefail
: "${DOTFILES:=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
# shellcheck source=../lib.sh
source "$DOTFILES/lib.sh"

ensure_dir "$HOME/.config/gh"
link gh/config.yml "$HOME/.config/gh/config.yml"
