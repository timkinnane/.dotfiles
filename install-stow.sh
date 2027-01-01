#!/bin/bash

STOWS=$DOTFILES/config

#
# Keep machine-specific paths in app settings out of commits (see .gitattributes)
# The paths are written back by helpers/lmstudio.sh and helpers/warp.sh
#
git -C $DOTFILES config filter.lmstudio-local.clean \
  "sed '/\"downloadsFolder\":/d'"
git -C $DOTFILES config filter.warp-local.clean \
  "sed 's|^new_window = .*|new_window = { custom_dir = \"\", mode = \"previous_dir\" }|'"

#
# Link user configs with Stow
#
echo -e "\n🔗 Linking Stow packages"
command stow --target $HOME --dir $STOWS -S stow # link stow config before creating other links
command stow --target $HOME --dir $STOWS -S --no-folding git warp mise zim zsh claude lmstudio
