# Export Obsidian path for other tools to use it.
secret export DOCS_VAULT --silent

# Link Skills and Plans folders in Obsidian Vault as the default path for agents
# I use Obsidian to manually review and write skills/plans to leverage simpler markdown editing
if [ -v DOCS_VAULT ]; then
  [ ! -e $HOME/.claude/plans ] && ln -s $DOCS_VAULT/Plans $HOME/.claude/plans
fi
