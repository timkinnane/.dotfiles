#!/bin/bash

STOWS=$DOTFILES/config

#
# Link user configs with Stow
#
echo -e "\n🔗 Linking Stow packages"
command stow --target $HOME --dir $STOWS -S stow # link stow config before creating other links
command stow --target $HOME --dir $STOWS -S --no-folding git warp mise zim zsh claude lmstudio
