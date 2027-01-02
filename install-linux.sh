#!/bin/bash
# A Linux server for coding: the shell, its aliases and the command line tools, without the desktop apps.
# Each dot.yaml decides what Linux gets. No sudo needed if you own /home/linuxbrew/.linuxbrew.
# Safe to run again. BRANCH=name takes another branch of this repo.
set -euo pipefail
BREW=/home/linuxbrew/.linuxbrew/bin/brew

[ -x "$BREW" ] || NONINTERACTIVE=1 /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
eval "$("$BREW" shellenv)"
command -v rotz >/dev/null || brew install volllly/tap/rotz
[ -d ~/.dotfiles ] || git clone https://github.com/michaelmass/dotfiles.git ~/.dotfiles
cd ~/.dotfiles
if [ -n "${BRANCH:-}" ]; then git fetch -q origin "$BRANCH"; git checkout -q "$BRANCH"; fi
git pull -q --ff-only

rotz link -f
# shellcheck disable=SC1090
source ~/.bashrc
rotz install
