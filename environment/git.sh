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
