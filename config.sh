DOTFILES_GIT_CONFIG="$DOTFILES/config/git/.gitconfig"
DOTFILES_NPM_CONFIG="$DOTFILES/config/npm/.npmrc"

# Use secrets to write personal git config and include dotfiles
git config --global user.name "$GIT_NAME"
git config --global user.email "$GIT_EMAIL"
git config --global user.username "$GIT_USERNAME"
git config --global include.path "$DOTFILES_CONFIG"
echo "✅ Git user config written and including $DOTFILES_CONFIG\n"

# Render environment variables in .npmrc template and write to ~/.npmrc
envsubst < $DOTFILES_NPM_CONFIG | cat | grep -v '^#' >| ~/.npmrc
echo "✅ NPM user config written and including $DOTFILES_NPM_CONFIG\n"
