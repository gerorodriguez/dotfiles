#!/usr/bin/env bash
set -euo pipefail
: "${DOTFILES:=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
# shellcheck source=../lib.sh
source "$DOTFILES/lib.sh"

link git/gitconfig "$HOME/.gitconfig"
ensure_dir "$HOME/.config/git"
link git/ignore "$HOME/.config/git/ignore"
