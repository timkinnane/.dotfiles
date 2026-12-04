export DOTFILES=$HOME/.dotfiles

# Extend path with Homebrew and user binary paths
export PATH=/usr/local/sbin:$PATH
export PATH=/usr/bin:$PATH
export PATH=/usr/sbin:$PATH
export PATH=/sbin:$PATH
export PATH=/bin:$PATH
export PATH=/private/tmp:$PATH
export PATH=/usr/local/bin:$PATH
export PATH=$HOME/bin:$PATH
export PATH=$HOME/.local/bin:$PATH
export PATH=$HOME/.lmstudio/bin:$PATH
export PATH=/opt/homebrew/bin:$PATH
export PATH=/opt/homebrew/sbin:$PATH
export PATH=/opt/homebrew/opt/icu4c/sbin:$PATH
export MANPATH=/usr/local/man:$MANPATH

# Source secrets lib first
source $DOTFILES/environment/secret.sh

# Export dotfiles secrets
secret export NPM_TOKEN --silent
secret export GITHUB_NPM_TOKEN --silent
secret export HOME_TOWN --silent
secret export DEV_PATH --silent
secret export GIT_NAME --silent
secret export GIT_EMAIL --silent
secret export GIT_USERNAME --silent
secret export DOCS_VAULT --silent

# Export personal aliases
alias dotfiles='cd $DOTFILES'
alias dotfiles-install='. $DOTFILES/install.sh'
alias dotfiles-install-repo='. $DOTFILES/install-repo.sh'
alias dotfiles-install-brew='. $DOTFILES/install-brew.sh'
alias dotfiles-install-stow='. $DOTFILES/install-stow.sh'
alias dotfiles-config='. $DOTFILES/config.sh'
alias dotfiles-docs='glow $DOTFILES/docs/README.md'

# Source environment vars, aliases and helper functions
# - Secrets first for use in other configs
# - Any currently unused are disabled but remain to toggle when needed
source $DOTFILES/helpers/secrets.sh
# source $DOTFILES/environment/awssdk.sh
# source $DOTFILES/environment/certs.sh
source $DOTFILES/environment/git.sh
# source $DOTFILES/environment/golang.sh
source $DOTFILES/environment/hyper.sh
# source $DOTFILES/environment/icu.sh
source $DOTFILES/environment/java.sh
source $DOTFILES/environment/mise.sh
source $DOTFILES/environment/pnpm.sh
source $DOTFILES/environment/zsh.sh
source $DOTFILES/helpers/claude.sh
# source $DOTFILES/helpers/granted.sh
source $DOTFILES/helpers/homebrew.sh
source $DOTFILES/helpers/kindle.sh
source $DOTFILES/helpers/node.sh
source $DOTFILES/helpers/ports.sh
source $DOTFILES/helpers/search.sh
source $DOTFILES/helpers/utils.sh
source $DOTFILES/helpers/weather.sh
source $DOTFILES/helpers/worktrees.sh

# Guard terminal extensions from Warp for compatibility
if [[ "$TERM_PROGRAM" != "WarpTerminal" ]]; then
  source $DOTFILES/environment/prompt.sh
else
  # Warpify ZSH
  printf '\eP$f{"hook": "SourcedRcFileForWarp", "value": { "shell": "zsh"}}\x9c'
fi

# Source ZimFW last to reference all other environment extensions
source $DOTFILES/environment/zim.sh
