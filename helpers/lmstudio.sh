# Export LM Studio models folder from secrets
secret export MODELS_PATH --silent

# LM Studio only reads this from its settings file, so write it there if it differs.
# The git clean filter in install-stow.sh keeps the path out of commits.
if [ -v MODELS_PATH ]; then
  () {
    local file=$DOTFILES/config/lmstudio/.lmstudio/settings.json
    local line="  \"downloadsFolder\": \"$MODELS_PATH\","
    grep -qxF -- "$line" $file && return
    local updated="$(awk -v line="$line" '/"downloadsFolder":/ {next} {print} NR==1 {print line}' $file)"
    [[ -n $updated ]] && print -rn -- "$updated" >| $file
  }
fi
