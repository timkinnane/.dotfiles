#!/bin/bash

export DOTFILES=$HOME/.dotfiles

. $DOTFILES/install-repo.sh
. $DOTFILES/install-brew.sh
. $DOTFILES/install-stow.sh

# Done
echo -e "\n💟 DotFiles installed, restart shell for changes to take effect"

# Prompt to open docs
echo -e "\n📓 Open documentation for next steps with:\n   glow \$DOTFILES/docs/README.md"
