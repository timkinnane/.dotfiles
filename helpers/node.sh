# Node Helpers

## Print package.json scripts
alias scripts="cat package.json | jq '.scripts'"

# Prints NUL-separated node_modules paths under $1 (or .), without searching
# inside them, or reports none found and returns 1
_node_modules_paths () {
  local found
  found=$(find "${1:-.}" -type d -name node_modules -prune -print0)
  [[ -n "$found" ]] || { echo "No node_modules found within ${${1:-.}:a}" >&2; return 1; }
  print -rn -- "${found%$'\0'}"
}

## Find and list size of all node modules paths recursively
find_node_modules () {
  local found
  found=$(_node_modules_paths "$1") || return 1
  du -sh "${(@0)found}"
}

## Pick node_modules paths (found as above) to delete, largest first
rm_node_modules () {
  local -a paths sizes options picked selected
  local found i size line
  found=$(_node_modules_paths "$1") || return 1
  paths=("${(@0)found}")

  # Size each dir on its own (one du over many dirs counts shared hardlinks
  # once). Lines are "size<TAB>index", so no path text is ever parsed back.
  for i in {1..$#paths}; do
    size=${"$(du -sh -- "${paths[i]}")"%%$'\t'*}
    sizes+=("${size// /}"$'\t'"$i")
  done
  size=${"$(du -shc -- "${paths[@]}" | tail -1)"%%$'\t'*}
  local total=${size// /}

  # Options are "label<US>value", gum shows the label and returns the value.
  # Cancel is first so Enter with nothing selected (which returns the item
  # under the cursor) does nothing.
  local sep=$'\x1f'
  options=("Cancel${sep}cancel")
  for line in "${(@f)$(print -rl -- "${sizes[@]}" | sort -rh)}"; do
    i=${line#*$'\t'}
    options+=("${line%%$'\t'*}  ${paths[i]//$'\n'/\\n}${sep}$i")
  done
  options+=("Delete all ($total)${sep}all")

  picked=("${(@f)$(gum choose --no-limit --height 20 --label-delimiter "$sep" \
    --header "Select node_modules to delete (space to select, enter to confirm)" \
    -- "${options[@]}")}")
  picked=(${picked:#})
  (( $#picked && ! ${picked[(Ie)cancel]} )) || return 0

  if (( ${picked[(Ie)all]} )); then
    selected=("${paths[@]}")
    gum confirm --default=false "Delete ALL ${#selected} node_modules dirs ($total)?" || return 0
  else
    for i in "${picked[@]}"; do selected+=("${paths[i]}"); done
    print -rl -- "${selected[@]//$'\n'/\\n}"
    gum confirm --default=false "Delete these ${#selected} node_modules dir(s)?" || return 0
  fi

  local dir
  for dir in "${selected[@]}"; do
    rm -rf -- "$dir" && print -r -- "Deleted ${dir//$'\n'/\\n}"
  done
}
