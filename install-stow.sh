#!/bin/bash

DOTFILES=$HOME/.dotfiles
STOWS=$DOTFILES/config

#
# Link user configs with Stow
#
echo -e "\n🔗 Linking Stow packages"
command stow --target $HOME --dir $STOWS -S stow # link stow config before creating other links
command stow --target $HOME --dir $STOWS -S --no-folding git warp mise zim zsh claude lmstudio

#
# Link paths (stow only handles relative links, use vars to avoid committing paths in dotfiles)
#
if [ -v DOCS_VAULT ]; then
  [ ! -e $HOME/.lmstudio/skills ] && ln -s $DOCS_VAULT/Skills $HOME/.lmstudio/skills
  [ ! -e $HOME/.claude/skills ] && ln -s $DOCS_VAULT/Skills $HOME/.claude/skills
  [ ! -e $HOME/.claude/plans ] && ln -s $DOCS_VAULT/Plans $HOME/.claude/plans
fi
