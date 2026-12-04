## Search the current directory for string recursively
# In a git work tree, uses git grep so anything ignored (by local, global or
# info/exclude rules) is skipped, while untracked files are still searched.
search () {
  if git rev-parse --is-inside-work-tree &>/dev/null; then
    git --no-pager grep -ni --untracked -e "$*" -- .
  else
    grep -rni --exclude-dir={node_modules,.git} "$*" .
  fi
}
