#!/bin/bash

DOTFILES=$HOME/.dotfiles

#
# Install Homebrew bundle
#
echo -e "\n🍺 Installing Homebrew bundle (takes some time ⏳)"
command brew bundle install --file=$DOTFILES/brewfile
