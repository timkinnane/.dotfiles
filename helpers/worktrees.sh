# Git Worktree Helpers

# Record which worktree is active for a repo, so `dev <repo>` can resume it.
# Only tracks linked worktrees nested inside a repo root that keeps its git data
# in .bare, wherever it sits under $DEV_PATH. Uses >| as noclobber is set.
_track_active_worktree() {
  [[ "$PWD" == "$DEV_PATH"/* ]] || return
  local info common root top
  info=$(git rev-parse --path-format=absolute --git-common-dir --show-toplevel 2>/dev/null) || return
  common="${info%%$'\n'*}"
  top="${info#*$'\n'}"
  [[ "${common:t}" == .bare ]] || return
  root=${common:h}
  [[ "$top" == "$root"/* ]] || return
  print -r -- "${top#$root/}" >| "$root/.last-worktree"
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
    git clone --bare "$1" $DEV_PATH/"$name"/.bare || return
    cd $DEV_PATH/"$name"
    echo "gitdir: ./.bare" > .git

    # Checkout the default branch as the initial worktree
    local branch
    branch=$(git symbolic-ref --short HEAD)
    git worktree add "$branch" "$branch"
    echo "$branch" >| .last-worktree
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

# Worktree helpers. Run as `worktree <command>`.
#   convert         Move a non-bare repo into <root>/.bare plus one worktree per
#                   branch. Uncommitted, untracked and ignored files are kept.
#   refactor        Move a bare repo's git data, kept in the root or in
#                   <root>/.git, into <root>/.bare
#   clean           Remove worktrees and branches whose pull request has merged,
#                   after listing them and asking. Needs the gh CLI.
#                   convert, refactor and clean only run from the repo root
#   create, remove, guard
#                   Tool hooks, which read the hook's JSON on stdin
# The subshell body keeps options and exits contained.
worktree() (
  emulate -R zsh
  setopt errexit nounset pipefail

  case "${1:-}" in
    (convert|refactor|clean)
      (( $# == 1 )) || _worktree_die "$1 takes no arguments, run it from the repo root"
      _worktree_$1 ;;
    (create) _worktree_create ;;
    (remove) _worktree_remove ;;
    (guard) _worktree_guard ;;
    (*) print -ru2 -- "usage: worktree <convert|refactor|clean|create|remove|guard>"; exit 1 ;;
  esac
)

_worktree_die() {
  print -ru2 -- "worktree: $*"
  exit 1
}

_worktree_convert() {
  local root git_dir branch default stage dir entry state
  root=$(git rev-parse --path-format=absolute --show-toplevel) || _worktree_die "not a git working tree: $PWD"
  [[ "${PWD:A}" == "${root:A}" ]] || _worktree_die "run this from the repo root: $root"
  git_dir="$root/.git"

  # Check everything before moving anything
  [[ -d "$git_dir" ]] || _worktree_die "$root is already a worktree or a submodule"
  [[ "$(git -C "$root" config --bool core.bare || true)" != true ]] || _worktree_die "$root is already bare"
  branch=$(git -C "$root" symbolic-ref --quiet --short HEAD) || _worktree_die "HEAD is detached, check out a branch first"
  git -C "$root" rev-parse --quiet --verify HEAD >/dev/null || _worktree_die "$branch has no commits yet"
  [[ "$(git -C "$root" worktree list --porcelain | grep -c '^worktree ')" == 1 ]] ||
    _worktree_die "remove or prune the existing linked worktrees first (git worktree list)"
  [[ ! -e "$git_dir/modules" && ! -e "$root/.gitmodules" ]] || _worktree_die "repos with submodules are not supported"
  [[ ! -e "$root/.bare" ]] || _worktree_die "$root/.bare already exists"
  for state in MERGE_HEAD CHERRY_PICK_HEAD REVERT_HEAD BISECT_LOG rebase-merge rebase-apply index.lock; do
    [[ ! -e "$git_dir/$state" ]] || _worktree_die "finish the operation in progress first ($state)"
  done

  default=$(git -C "$root" symbolic-ref --quiet --short refs/remotes/origin/HEAD || true)
  default=${default#origin/}
  if [[ -z "$default" ]]; then
    default=$branch
    for entry in master main; do
      git -C "$root" show-ref --verify --quiet "refs/heads/$entry" && default=$entry
    done
  fi

  # Stage the files first, as one may share its name with a new worktree dir
  stage=$(mktemp -d "$root/.convert.XXXXXX")
  for entry in "$root"/*(DN); do
    [[ "$entry" == "$git_dir" || "$entry" == "$stage" ]] || mv -- "$entry" "$stage/"
  done

  mv -- "$git_dir" "$root/.bare"
  print -r -- "gitdir: ./.bare" > "$root/.git"
  git -C "$root" config core.bare true

  dir="$root/$branch"
  git -C "$root" worktree add --quiet --no-checkout "$dir" "$branch"
  for entry in "$stage"/*(DN); do
    mv -- "$entry" "$dir/"
  done
  rmdir "$stage"
  # Keep what was staged
  mv -- "$root/.bare/index" "$(git -C "$dir" rev-parse --absolute-git-dir)/index"

  # The bare repo's HEAD marks the default branch
  git -C "$root" symbolic-ref HEAD "refs/heads/$default"
  [[ "$default" == "$branch" ]] || git -C "$root" worktree add --quiet "$root/$default" "$default"

  print -r -- "$branch" >| "$root/.last-worktree"
  print -r -- "Converted. Your files are now in $dir"
  print -r -- "Run: cd ${(q)dir}"
}

_worktree_refactor() {
  local common root entry wt
  local -a data worktrees
  common=$(git rev-parse --path-format=absolute --git-common-dir) || _worktree_die "not a git repo: $PWD"

  [[ "$(git --git-dir="$common" config --bool core.bare || true)" == true ]] ||
    _worktree_die "not a bare repo, use: worktree convert"
  [[ "${common:t}" != .bare ]] || _worktree_die "git data is already in $common"
  root=$common
  [[ "${common:t}" != .git ]] || root=${common:h}
  [[ "${PWD:A}" == "${root:A}" ]] || _worktree_die "run this from the repo root: $root"
  [[ ! -e "$root/.bare" && ( "$root" != "$common" || ! -e "$root/.git" ) ]] ||
    _worktree_die "$root/.git or $root/.bare is in the way"

  worktrees=("${(@f)$(git --git-dir="$common" worktree list --porcelain | sed -n 's/^worktree //p')}")
  worktrees=(${worktrees:#$common})
  worktrees=(${worktrees:#$root})

  if [[ "$root" != "$common" ]]; then
    mv -- "$common" "$root/.bare"
  else
    # Only known git files move, so anything else in the root stays put
    data=(HEAD FETCH_HEAD ORIG_HEAD config description packed-refs shallow index gc.log
      branches hooks info logs objects refs worktrees modules lfs rr-cache)
    for wt in $worktrees; do
      for entry in $data; do
        [[ "$wt/" != "$common/$entry/"* ]] || _worktree_die "worktree $wt clashes with git's $entry dir, move it first"
      done
    done

    mkdir "$common/.bare"
    for entry in $data; do
      [[ ! -e "$common/$entry" ]] || mv -- "$common/$entry" "$common/.bare/"
    done
  fi
  print -r -- "gitdir: ./.bare" > "$root/.git"

  # Point existing worktrees at the new location
  for wt in $worktrees; do
    [[ ! -d "$wt" ]] || git -C "$root" worktree repair "$wt" >/dev/null 2>&1 ||
      _worktree_die "could not relink $wt, run: git -C $root worktree repair $wt"
  done

  print -r -- "Moved git data to $root/.bare"
}

# A branch counts as merged only if GitHub has a merged pull request for it that
# contains every local commit. Git's own merged check misses squash merges.
_worktree_clean() {
  local root common default line dir="" branch="" locked="" head oid merged changes reply
  local -a found
  common=$(git rev-parse --path-format=absolute --git-common-dir) || _worktree_die "not a git repo: $PWD"
  [[ "${common:t}" == .bare ]] || _worktree_die "clean needs a repo that keeps its git data in .bare"
  root=${common:h}
  [[ "${PWD:A}" == "${root:A}" ]] || _worktree_die "run this from the repo root: $root"
  (( $+commands[gh] || $+functions[gh] )) || _worktree_die "clean needs the gh CLI"
  default=$(git symbolic-ref --short HEAD)

  # Porcelain output is one block per worktree, each ending in a blank line
  for line in "${(@f)$(git worktree list --porcelain)}" ""; do
    case "$line" in
      ("worktree "*) dir=${line#worktree } ;;
      ("branch "*) branch=${line#branch refs/heads/} ;;
      (locked*) locked=1 ;;
      ("")
        if [[ -n "$branch" && "$branch" != "$default" && -z "$locked" && -d "$dir" ]]; then
          head=$(git -C "$dir" rev-parse HEAD)
          oid=$(cd "$dir" && gh pr list --head "$branch" --state merged --json headRefOid --jq '.[].headRefOid') ||
            _worktree_die "could not look up pull requests for $branch"
          merged=""
          for oid in ${(f)oid}; do
            [[ "$head" == "$oid" ]] || git merge-base --is-ancestor "$head" "$oid" 2>/dev/null || continue
            merged=1
          done
          if [[ -n "$merged" ]]; then
            changes=$(git -C "$dir" status --porcelain)
            if [[ -n "$changes" ]]; then
              print -r -- "Keeping $dir: merged, but has uncommitted or untracked files"
            else
              found+=("$dir" "$branch")
            fi
          fi
        fi
        dir="" branch="" locked="" ;;
    esac
  done

  if (( ! $#found )); then
    print -r -- "Nothing to clean."
    return 0
  fi

  print -r -- "Merged, ready to remove (gitignored files in them are deleted too):"
  for dir branch in "${found[@]}"; do
    print -r -- "  $dir  [$branch]"
  done
  print -n -- "Remove these worktrees and their branches? [y/N] "
  read -r reply || reply=""
  [[ "$reply" == [yY] ]] || { print -r -- "Nothing removed."; return 0 }

  for dir branch in "${found[@]}"; do
    git worktree remove "$dir"
    git branch -D "$branch"
  done
}

# Repos using .bare get worktrees at the repo root, beside main/. Non-bare repos get them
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
    [[ "${common:t}" == .bare ]] ||
      _worktree_die "create: unsupported bare layout, run 'worktree refactor' in ${common%/.git}"
    root=${common:h}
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
