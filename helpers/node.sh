# Node Helpers

## Print package.json scripts
alias scripts="cat package.json | jq '.scripts'"

## Find and list size of all node modules paths recursively
find_node_modules () {
  find "${1:-.}" -type d -name node_modules -exec du -sh {} +
}
