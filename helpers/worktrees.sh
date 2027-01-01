# Git Worktree Helpers

# Record which worktree is active for a repo, so `dev <repo>` can resume it
# Only tracks linked worktrees nested inside a bare repo dir (the layout `dev`
# creates), wherever it sits under $DEV_PATH. Uses >| as noclobber is set.
_track_active_worktree() {
  [[ "$PWD" == "$DEV_PATH"/* ]] || return
  [[ "$(git config --bool core.bare 2>/dev/null)" == true ]] || return
  local info common top
  info=$(git rev-parse --path-format=absolute --git-common-dir --show-toplevel 2>/dev/null) || return
  common="${info%%$'\n'*}"
  top="${info#*$'\n'}"
  [[ "$top" == "$common"/* ]] || return
  print -r -- "${top#$common/}" >| "$common/.last-worktree"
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

# Worktree helpers, used primarily for agent hooks. Run as `worktree <create|remove|guard>`.
# Set in agent hook's JSON on stdin. The subshell body keeps options and exits contained.
worktree() (
  emulate -R zsh
  setopt errexit nounset pipefail

  case "${1:-}" in
    (create) _worktree_create ;;
    (remove) _worktree_remove ;;
    (guard) _worktree_guard ;;
    (*) print -ru2 -- "usage: worktree <create|remove|guard>"; exit 1 ;;
  esac
)

# Bare repos get worktrees at the repo root, beside main/. Other repos get them
# under .claude/worktrees/. Replaces the agent's own git logic, so stdout must be
# the new path and nothing else.
_worktree_create() {
  local input name cwd common root dir branch default base remote local_ref src file
  input=$(cat)
  name=$(jq -er '.name' <<<"$input")
  cwd=$(jq -er '.cwd' <<<"$input")

  if [[ "$name" == -* || "$name" == /* || "$name" == *..* ]]; then
    print -ru2 -- "worktree create: unsafe name: $name"
    exit 1
  fi

  common=$(git -C "$cwd" rev-parse --path-format=absolute --git-common-dir)

  if [[ "$(git --git-dir="$common" config --bool core.bare || true)" == true ]]; then
    # Either a plain bare clone, or <root>/.bare with a <root>/.git pointer file
    root=$common
    [[ "${common:t}" == .bare ]] && root=${common:h}
    dir="$root/$name"
    branch=$name
    default=$(git --git-dir="$common" symbolic-ref --short HEAD)
  else
    root=${common%/.git}
    dir="$root/.claude/worktrees/${name//\//+}"
    branch="worktree-${name//\//+}"
    default=$(git -C "$cwd" symbolic-ref --short refs/remotes/origin/HEAD 2>/dev/null || true)
    default=${default#origin/}
  fi

  if [[ -e "$dir" ]]; then
    print -ru2 -- "worktree create: $dir already exists"
    exit 1
  fi

  if git --git-dir="$common" show-ref --verify --quiet "refs/heads/$branch"; then
    git --git-dir="$common" worktree add "$dir" "$branch" >&2
  else
    # Branch from the default branch, preferring origin's copy when it is ahead
    base=$(git -C "$cwd" rev-parse HEAD 2>/dev/null || true)
    if [[ -n "$default" ]]; then
      remote="refs/remotes/origin/$default"
      local_ref="refs/heads/$default"
      if git --git-dir="$common" show-ref --verify --quiet "$local_ref"; then
        base=$local_ref
        git --git-dir="$common" merge-base --is-ancestor "$local_ref" "$remote" 2>/dev/null && base=$remote
      elif git --git-dir="$common" show-ref --verify --quiet "$remote"; then
        base=$remote
      fi
    fi
    git --git-dir="$common" worktree add --no-track -b "$branch" "$dir" "$base" >&2
  fi

  # A new worktree only has tracked files. A project can list gitignored local
  # files it also needs (e.g. .env, config/secrets.json) in .worktreeinclude,
  # using .gitignore syntax. An agent may copy those itself, but not when a hook
  # replaces its git logic, so copy them here from
  # the current worktree (the default branch's if run from a bare repo root).
  # Only files that match the list and are also gitignored are copied.
  src=$(git -C "$cwd" rev-parse --show-toplevel 2>/dev/null || true)
  [[ -n "$src" ]] || src="$root/$default"
  if [[ -f "$src/.worktreeinclude" ]]; then
    git -C "$src" ls-files --others --ignored --exclude-from=.worktreeinclude -z |
      while IFS= read -r -d '' file; do
        git -C "$src" check-ignore -q -- "$file" || continue
        mkdir -p "$dir/${file:h}"
        cp -p "$src/$file" "$dir/$file"
      done >&2
  fi

  print -r -- "$dir"
}

# Never forces: a worktree with uncommitted or untracked files is kept, and an
# unmerged branch survives its worktree.
_worktree_remove() {
  local dir common branch default
  dir=$(jq -er '.worktree_path')
  [[ -d "$dir" ]] || return 0

  common=$(git -C "$dir" rev-parse --path-format=absolute --git-common-dir)
  branch=$(git -C "$dir" symbolic-ref --quiet --short HEAD || true)
  default=$(git --git-dir="$common" symbolic-ref --quiet --short HEAD || true)

  if [[ -n "$branch" && "$branch" == "$default" ]]; then
    print -ru2 -- "worktree remove: refusing to remove the $default worktree"
    exit 1
  fi

  git --git-dir="$common" worktree remove "$dir" >&2
  [[ -z "$branch" ]] || git --git-dir="$common" branch -d "$branch" >&2 || true
}

# The create hook doesn't see a `git worktree add` that an agent runs in a
# shell, so block nested worktree dirs in bare repos (exit 2 blocks the call).
_worktree_guard() {
  local input cmd cwd common
  input=$(cat)
  cmd=$(jq -r '.tool_input.command // ""' <<<"$input")
  cwd=$(jq -r '.cwd // ""' <<<"$input")

  [[ "$cmd" =~ 'git.*worktree +add' ]] || return 0
  [[ "$cmd" =~ '\.claude/worktrees|\.worktrees/' ]] || return 0
  common=$(git -C "$cwd" rev-parse --path-format=absolute --git-common-dir 2>/dev/null) || return 0
  [[ "$(git --git-dir="$common" config --bool core.bare || true)" == true ]] || return 0

  print -ru2 -- "This is a bare repo: create worktrees at the repo root, as siblings of main/ (from main: git worktree add ../<branch> -b <branch>)."
  exit 2
}
