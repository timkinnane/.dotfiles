# Open new Warp windows in the projects folder (DEV_PATH is exported in .zshrc)
# Warp only reads this from its settings file, so write it there if it differs.
# The git clean filter in install-stow.sh keeps the path out of commits.
if [ -n "$DEV_PATH" ]; then
  () {
    local file=$DOTFILES/config/warp/.warp/settings.toml
    local line="new_window = { custom_dir = \"$DEV_PATH\", mode = \"custom_dir\" }"
    grep -qxF -- "$line" $file && return
    local updated="$(awk -v line="$line" '/^new_window = / {print line; next} {print}' $file)"
    [[ -n $updated ]] && print -r -- "$updated" >| $file
  }
fi
