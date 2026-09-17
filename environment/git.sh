# Git Configs
# Stop git scanning up the directory tree into home path
# https://git-scm.com/docs/git#Documentation/git.txt-codeGITCEILINGDIRECTORIEScode
export GIT_CEILING_DIRECTORIES=$HOME

alias gh-login="gh auth login -p ssh -h github.com -w --skip-ssh-key"
alias gh-export="export GITHUB_TOKEN=$(gh auth token)"
alias gt="gittower ."
