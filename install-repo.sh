#!/bin/bash

#
# Clone and checkout DotFiles
#
if [ ! -d "$DOTFILES" ]; then
  echo -e "🟡 Cloning DotFiles to $DOTFILES\n"
  command gh repo clone timkinnane/.dotfiles $DOTFILES
  command cd $DOTFILES
else
  echo -e "\n✅ DotFiles repo exists at $DOTFILES"
fi
