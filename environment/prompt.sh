# Use Dracula Theme for shell and prompt
LSCOLORS=ExFxBxDxCxegedabagacad
export BAT_THEME="Dracula"

# Starship
# https://starship.rs/
# Fix unsightly colours in prompt ;)
eval "$(starship init zsh)"

# Set window/tab title to working dir on change
function set_win_title() {
  echo -ne "\033]0; $(basename "$PWD") \007"
}
precmd_functions+=(set_win_title)
