# GIT CONFIGS

# Stop git scanning up the directory tree into home path
# https://git-scm.com/docs/git#Documentation/git.txt-codeGITCEILINGDIRECTORIEScode
export GIT_CEILING_DIRECTORIES=$HOME

alias ghtoken="export GITHUB_TOKEN=\"$(gh auth token)\""

alias gt="gittower ."

# Use pinentry-mac for graphical signing in git clients
# Set terminal fallback for GPG git commit signing
export GPG_TTY=$(tty)
# Requires following GPG agent configs:
# echo "pinentry-program $(which pinentry-mac)" >> ~/.gnupg/gpg-agent.conf
# echo "allow-loopback-pinentry" >> ~/.gnupg/gpg-agent.conf
# echo "pinentry-mode loopback" >> ~/.gnupg/gpg.conf

# GIT HELPERS

# Record which worktree is active for a repo, so `work <repo>` can resume it
_track_active_worktree() {
  local rel="${PWD#$DEV_PATH/}"
  [[ "$rel" == "$PWD" ]] && return
  local repo="${rel%%/*}"
  local worktree="${rel#*/}"
  [[ "$worktree" == "$rel" ]] && return
  echo "${worktree%%/*}" > "$DEV_PATH/$repo/.last-worktree" 2>/dev/null
}
precmd_functions+=(_track_active_worktree)

# Dev function creates or moves to a project setup for worktree support
dev() {
  mkdir -p $DEV_PATH

  if [[ $# -eq 0 ]]; then
    cd $DEV_PATH
  elif [[ "$1" =~ ^(https?|git|file):// ]] || [[ "$1" =~ ^git@ ]]; then
    # Clone as bare repo from URL
    local name="${1##*/}"
    name="${name%.git}"
    git clone --bare "$1" $DEV_PATH/"$name"
    cd $DEV_PATH/"$name"

    # Checkout the default branch as the initial worktree
    local branch
    branch=$(git symbolic-ref --short HEAD)
    git worktree add "$branch" "$branch"
    echo "$branch" > .last-worktree
    cd "$branch"
  else
    # Change to local repo, resuming its last active worktree if known
    cd $DEV_PATH/"$1"
    if [[ -f .last-worktree ]]; then
      local worktree
      worktree=$(<.last-worktree)
      [[ -d "$worktree" ]] && cd "$worktree"
    fi
  fi
}
