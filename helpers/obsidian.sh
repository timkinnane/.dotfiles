# Export Obsidian path for other tools to use it.
secret export DOCS_VAULT --silent

# Link Skills and Plans folders in Obsidian Vault as the default path for agents
# I use Obsidian to manually review and write skills/plans to leverage simpler markdown editing
export AGENT_SKILLS_DIR="$DOCS_PATH/Skills"
export AGENT_PLANS_DIR="$DOCS_PATH/Plans"
if [ -v DOCS_VAULT ]; then
  [ ! -e $HOME/.lmstudio/skills ] && ln -s $AGENT_SKILLS_DIR $HOME/.lmstudio/skills
  [ ! -e $HOME/.claude/skills ] && ln -s $AGENT_SKILLS_DIR $HOME/.claude/skills
  [ ! -e $HOME/.claude/plans ] && ln -s $AGENT_PLANS_DIR $HOME/.claude/plans
fi
