#!/usr/bin/env bash
# Solo preferencias. auth.json, sesiones, binarios y memoria no se versionan.
set -euo pipefail
: "${DOTFILES:=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
# shellcheck source=../lib.sh
source "$DOTFILES/lib.sh"

link grok/config.toml "$HOME/.grok/config.toml"
link grok/trusted_folders.toml "$HOME/.grok/trusted_folders.toml"
