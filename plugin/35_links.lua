-- Web links (port of ~/.emacs.d/user-lisp/links.el) ==========================

local links = require('links')
links.setup({
  quick_links = Config.quick_links,
})

local function map(lhs, rhs, desc)
  vim.keymap.set('n', lhs, rhs, { desc = desc })
end

map('<Leader>ol', links.bookmarks, 'Web bookmarks')
map('<Leader>gr', links.project_repository, 'Open project repository')
map('<Leader>gp', links.current_branch_pull_request, 'Open or create current branch PR')
map('<Leader>gP', links.project_pull_requests, 'Select project pull request')
map('<Leader>gi', links.current_branch_pull_request_info, 'Show current branch PR status')

-- Mark the existing `<Leader>l` group as links + other file actions.
for _, clue in ipairs(Config.leader_group_clues or {}) do
  if clue.keys == '<Leader>l' then clue.desc = '+Links/Other' end
end
