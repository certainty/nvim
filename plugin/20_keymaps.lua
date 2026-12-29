-- ┌─────────────────┐
-- │ Custom mappings │
-- └─────────────────┘
--
-- This file contains definitions of custom general and Leader mappings.
--
-- Leader prefixes mirror the Emacs `my/leader-map` structure:
--   f/F file, . dired(file dir), e project dir, b/B buffers, / ripgrep
--   n notes, o open, p project, x editing, s search, g git
--   t tasks, d diagnostics, w windows, l localleader, , PMD
-- Additional Neovim-only keys are noted in README.

-- General mappings ===========================================================

-- Use this section to add custom general mappings. See `:h vim.keymap.set()`.

-- An example helper to create a Normal mode mapping
local nmap = function(lhs, rhs, desc)
  -- See `:h vim.keymap.set()`
  vim.keymap.set('n', lhs, rhs, { desc = desc })
end

-- Paste linewise before/after current line
-- Usage: `yiw` to yank a word and `]p` to put it on the next line.
nmap('[p', '<Cmd>exe "iput! " . v:register<CR>', 'Paste Above')
nmap(']p', '<Cmd>exe "iput "  . v:register<CR>', 'Paste Below')

-- Leave terminal mode with <C-Esc> (default is <C-\><C-n>).
-- <Esc> itself stays available to programs running in the terminal.
vim.keymap.set('t', '<C-Esc>', '<C-\\><C-n>', { desc = 'Exit terminal mode' })

-- Expand-region style selection: in Visual mode, v expands to the next outer
-- tree-sitter node (falling back to LSP selection ranges when there is no
-- parser). Repeat v to keep growing; Esc exits Visual mode.
vim.keymap.set('x', 'v', function()
  if vim.treesitter.get_parser(nil, nil, { error = false }) then
    vim.treesitter.select('parent', vim.v.count1)
  else
    vim.lsp.buf.selection_range(vim.v.count1)
  end
end, { desc = 'Expand selection to parent node' })

-- Inverse: in Visual mode, Shift-V shrinks to the inner/child node.
vim.keymap.set('x', 'V', function()
  if vim.treesitter.get_parser(nil, nil, { error = false }) then
    vim.treesitter.select('child', vim.v.count1)
  else
    vim.lsp.buf.selection_range(-vim.v.count1)
  end
end, { desc = 'Shrink selection to child node' })

nmap('gw', function() MiniJump2d.start(MiniJump2d.builtin_opts.word_start) end, 'Jump to word')

-- Many general mappings are created by 'mini.basics'. See 'plugin/30_mini.lua'

-- stylua: ignore start
-- The next part (until `-- stylua: ignore end`) is aligned manually for easier
-- reading. Consider preserving this or remove `-- stylua` lines to autoformat.

-- Space mappings =============================================================

-- Leader/LocalLeader groups shown by mini.clue.
Config.leader_group_clues = {
  { mode = 'n', keys = '<Leader>g', desc = '+Git' },
  { mode = 'n', keys = '<Leader>n', desc = '+Notes' },
  { mode = 'n', keys = '<Leader>o', desc = '+Open' },
  { mode = 'n', keys = '<Leader>p', desc = '+Project' },
  { mode = 'n', keys = '<Leader>x', desc = '+Editing' },
  { mode = 'n', keys = '<Leader>s', desc = '+Search' },
  { mode = 'n', keys = '<Leader>t', desc = '+Tasks' },
  { mode = 'n', keys = '<Leader>tk', desc = '+Clock' },
  { mode = 'n', keys = '<Leader>d', desc = '+Diagnostics' },
  { mode = 'n', keys = '<Leader>w', desc = '+Windows' },
  { mode = 'n', keys = '<Leader>l', desc = '+LocalLeader' },
  { mode = 'n', keys = '<Leader>,', desc = '+PMD' },
  { mode = 'n', keys = '<LocalLeader>d', desc = '+Debug' },
  { mode = { 'n', 'x' }, keys = '<LocalLeader>e', desc = '+Eval/Send' },
  { mode = 'n', keys = '<LocalLeader>r', desc = '+REPL' },
}

Config.mini_ai_clues = {
  { mode = { 'o', 'x' }, keys = 'a(', desc = 'Around parentheses' },
  { mode = { 'o', 'x' }, keys = 'a[', desc = 'Around brackets' },
  { mode = { 'o', 'x' }, keys = 'a{', desc = 'Around braces' },
  { mode = { 'o', 'x' }, keys = 'a<', desc = 'Around angle brackets' },
  { mode = { 'o', 'x' }, keys = 'ab', desc = 'Around any bracket pair' },
  { mode = { 'o', 'x' }, keys = 'a"', desc = 'Around double quotes' },
  { mode = { 'o', 'x' }, keys = "a'", desc = 'Around single quotes' },
  { mode = { 'o', 'x' }, keys = 'a`', desc = 'Around backticks' },
  { mode = { 'o', 'x' }, keys = 'aq', desc = 'Around any quote' },
  { mode = { 'o', 'x' }, keys = 'aa', desc = 'Around argument' },
  { mode = { 'o', 'x' }, keys = 'af', desc = 'Around function call' },
  { mode = { 'o', 'x' }, keys = 'at', desc = 'Around tag' },
  { mode = { 'o', 'x' }, keys = 'aB', desc = 'Around buffer' },
  { mode = { 'o', 'x' }, keys = 'aC', desc = 'Around class' },
  { mode = { 'o', 'x' }, keys = 'aF', desc = 'Around function definition' },
  { mode = { 'o', 'x' }, keys = 'aK', desc = 'Around block' },
  { mode = { 'o', 'x' }, keys = 'aL', desc = 'Around loop' },
  { mode = { 'o', 'x' }, keys = 'aO', desc = 'Around conditional' },
  { mode = { 'o', 'x' }, keys = 'aP', desc = 'Around parameter' },
  { mode = { 'o', 'x' }, keys = 'aX', desc = 'Around comment' },
  { mode = { 'o', 'x' }, keys = 'a?', desc = 'Around prompted textobject' },
  { mode = { 'o', 'x' }, keys = 'i(', desc = 'Inside parentheses' },
  { mode = { 'o', 'x' }, keys = 'i[', desc = 'Inside brackets' },
  { mode = { 'o', 'x' }, keys = 'i{', desc = 'Inside braces' },
  { mode = { 'o', 'x' }, keys = 'i<', desc = 'Inside angle brackets' },
  { mode = { 'o', 'x' }, keys = 'ib', desc = 'Inside any bracket pair' },
  { mode = { 'o', 'x' }, keys = 'i"', desc = 'Inside double quotes' },
  { mode = { 'o', 'x' }, keys = "i'", desc = 'Inside single quotes' },
  { mode = { 'o', 'x' }, keys = 'i`', desc = 'Inside backticks' },
  { mode = { 'o', 'x' }, keys = 'iq', desc = 'Inside any quote' },
  { mode = { 'o', 'x' }, keys = 'ia', desc = 'Inside argument' },
  { mode = { 'o', 'x' }, keys = 'if', desc = 'Inside function call' },
  { mode = { 'o', 'x' }, keys = 'it', desc = 'Inside tag' },
  { mode = { 'o', 'x' }, keys = 'iB', desc = 'Inside buffer' },
  { mode = { 'o', 'x' }, keys = 'iC', desc = 'Inside class' },
  { mode = { 'o', 'x' }, keys = 'iF', desc = 'Inside function definition' },
  { mode = { 'o', 'x' }, keys = 'iK', desc = 'Inside block' },
  { mode = { 'o', 'x' }, keys = 'iL', desc = 'Inside loop' },
  { mode = { 'o', 'x' }, keys = 'iO', desc = 'Inside conditional' },
  { mode = { 'o', 'x' }, keys = 'iP', desc = 'Inside parameter' },
  { mode = { 'o', 'x' }, keys = 'iX', desc = 'Inside comment' },
  { mode = { 'o', 'x' }, keys = 'i?', desc = 'Inside prompted textobject' },
  { mode = { 'n' }, keys = 'sa', desc = 'Surround add' },
  { mode = { 'n' }, keys = 'sr', desc = 'Surround replace' },
  { mode = { 'n' }, keys = 'sd', desc = 'Surround delete' },
  { mode = { 'n' }, keys = 'sh', desc = 'Surround highlight' },
  { mode = { 'n' }, keys = 'sf', desc = 'Surround find' },
  { mode = { 'n' }, keys = 'sF', desc = 'Surround find backwards' },
}

local nmap_leader = function(key, rhs, desc, opts)
  vim.keymap.set('n', '<Leader>' .. key, rhs, vim.tbl_extend('force', { desc = desc }, opts or {}))
end
local xmap_leader = function(key, rhs, desc, opts)
  vim.keymap.set('x', '<Leader>' .. key, rhs, vim.tbl_extend('force', { desc = desc }, opts or {}))
end

local current_directory = function()
  local path = vim.api.nvim_buf_get_name(0)
  return path == '' and vim.fn.getcwd() or vim.fs.dirname(path)
end

local pick_current_directory_files = function()
  require('mini.pick').builtin.files(nil, { source = { cwd = current_directory() } })
end

local toggle_current_line_comment = function()
  local line = vim.api.nvim_win_get_cursor(0)[1]
  MiniComment.toggle_lines(line, line)
end

local toggle_visual_line_comments = function()
  local first = vim.fn.getpos('v')[2]
  local last = vim.api.nvim_win_get_cursor(0)[1]
  MiniComment.toggle_lines(math.min(first, last), math.max(first, last))
end

local project_root = function()
  return vim.fs.normalize(vim.fs.root(0, { '.git', 'Makefile' }) or vim.fn.getcwd())
end

local path_in_root = function(path, root)
  path = vim.fs.normalize(path)
  return path == root or vim.startswith(path, root .. '/')
end

-- Oil explorer mappings.
local open_oil_root = function()
  require('oil').open(project_root())
end

local open_oil_parent = function()
  require('oil').open(current_directory())
end

local find_file = function()
  vim.ui.input({ prompt = 'Find file: ', completion = 'file' }, function(input)
    if input == nil or input == '' then return end
    vim.cmd.edit(vim.fn.fnameescape(vim.fn.expand(input)))
  end)
end

local find_file_at_point = function()
  local target = vim.fn.expand('<cfile>')
  if target == '' then
    vim.notify('Nothing under cursor', vim.log.levels.INFO)
    return
  end
  if target:match('^%a[%w+.-]*://') then
    local ok, err = pcall(vim.ui.open, target)
    if not ok then vim.notify(tostring(err), vim.log.levels.ERROR) end
    return
  end
  vim.cmd.edit(vim.fn.fnameescape(target))
end

local terminal_state = { buf = nil, win = nil }
local toggle_terminal = function()
  if terminal_state.win and vim.api.nvim_win_is_valid(terminal_state.win) then
    vim.api.nvim_win_hide(terminal_state.win)
    terminal_state.win = nil
    return
  end

  vim.cmd('botright split')
  local win = vim.api.nvim_get_current_win()
  if terminal_state.buf and vim.api.nvim_buf_is_valid(terminal_state.buf) then
    vim.api.nvim_win_set_buf(win, terminal_state.buf)
  else
    vim.cmd.terminal()
    terminal_state.buf = vim.api.nvim_get_current_buf()
    vim.bo[terminal_state.buf].bufhidden = 'hide'
  end
  vim.api.nvim_win_set_height(win, math.max(5, math.floor(vim.o.lines * 0.3)))
  terminal_state.win = win
end

local pick_project_buffers = function()
  local pick = require('mini.pick')
  local root = project_root()
  local items = {}
  for _, bufnr in ipairs(vim.api.nvim_list_bufs()) do
    local name = vim.api.nvim_buf_get_name(bufnr)
    if vim.api.nvim_buf_is_valid(bufnr) and vim.bo[bufnr].buflisted and name ~= ''
      and path_in_root(name, root) then
      items[#items + 1] = { text = vim.fn.fnamemodify(name, ':.'), bufnr = bufnr }
    end
  end
  if #items == 0 then
    pick.builtin.buffers()
    return
  end
  pick.start({
    source = {
      name = 'Project buffers',
      items = items,
      choose = function(item) vim.api.nvim_set_current_buf(item.bufnr) end,
    },
  })
end

local revert_project_buffers = function()
  local root = project_root()
  for _, bufnr in ipairs(vim.api.nvim_list_bufs()) do
    local name = vim.api.nvim_buf_get_name(bufnr)
    if name ~= '' and vim.bo[bufnr].buflisted and path_in_root(name, root)
      and vim.fn.filereadable(name) == 1 then
      vim.api.nvim_buf_call(bufnr, function() vim.cmd('silent! checktime') end)
    end
  end
end

local workspace_symbols = function()
  local ok, err = pcall(function()
    require('mini.extra').pickers.lsp({ scope = 'workspace_symbol_live' })
  end)
  if not ok then vim.notify(tostring(err), vim.log.levels.ERROR) end
end

local document_symbols = function()
  local ok, err = pcall(function()
    require('mini.extra').pickers.lsp({ scope = 'document_symbol' })
  end)
  if not ok then vim.notify(tostring(err), vim.log.levels.ERROR) end
end

-- Org helpers (org.nvim). Paths come from custom.lua.
local org_path = function(path) return vim.fn.expand(path) end
local notes_directory = function() return org_path(Config.notes_directory or Config.org_directory or '~/org') end
local jots_file = function() return org_path(Config.org_default_notes_file or '~/org/inbox.org') end
local tasks_file = function()
  return org_path(Config.org_tasks_file or Config.org_default_notes_file or '~/org/inbox.org')
end

local org_action = function(method, ...)
  local ok, org = pcall(require, 'org')
  if ok then org[method](...) end
end

local note_capture = function() org_action('capture', 'n') end
local task_capture = function() org_action('capture', 't') end

-- Files / buffers / project ==================================================

nmap_leader('f', '<Cmd>Pick files<CR>', 'Files at project root')
nmap_leader('F', find_file, 'Find file')
nmap_leader('.', '<Cmd>Oil %:p:h<CR>', 'Oil file directory')
nmap_leader('e', open_oil_root, 'Oil project root')
nmap_leader('-', open_oil_parent, 'Oil parent directory')
nmap_leader('b', pick_project_buffers, 'Project buffers')
nmap_leader('B', function() require('mini.pick').builtin.buffers() end, 'Buffers')
nmap_leader('/', '<Cmd>Pick grep_live<CR>', 'Ripgrep in project')
nmap_leader('?', '<Cmd>Pick commands<CR>', 'Command picker')
nmap_leader('|', '<Cmd>vsplit<CR>', 'Vertical split')
nmap_leader('z', '.', 'Repeat last change')
nmap_leader('=', '=aF', 'Indent function', { remap = true })

-- Project prefix (Emacs `my/project-prefix-map` + Neovim project extras) ------

nmap_leader('pd', open_oil_root, 'Project dired (Oil)')
nmap_leader('pR', revert_project_buffers, 'Revert project buffers')

-- Notes prefix (Emacs `my/notes-prefix-map`) ---------------------------------

nmap_leader('n.', function() org_action('action', 'store_link') end, 'Store org link')
nmap_leader('nn', function() require('denote').new_note() end, 'New Denote note')
nmap_leader('nl', function() require('denote').insert_link() end, 'Insert Denote link')
nmap_leader('nr', function() require('denote').rename_current() end, 'Rename Denote note')
nmap_leader('nb', function() require('denote').backlinks() end, 'Show Denote backlinks')
nmap_leader('nj', note_capture, 'Capture note')
nmap_leader('nJ', function() vim.cmd.edit(vim.fn.fnameescape(jots_file())) end, 'Open notes inbox')
nmap_leader('ne', function() require('oil').open(notes_directory()) end, 'Notes directory')
nmap_leader('nf', function()
  require('mini.pick').builtin.files(nil, { source = { cwd = notes_directory() } })
end, 'Find note')
nmap_leader('n/', function()
  require('mini.pick').builtin.grep_live(nil, { source = { cwd = notes_directory() } })
end, 'Ripgrep notes')
nmap_leader('X', note_capture, 'Capture note')

-- Open prefix (Emacs `my/open-prefix-map`) -----------------------------------

nmap_leader('o.', find_file_at_point, 'Find file at point')
nmap_leader('ot', toggle_terminal, 'Toggle terminal')
nmap_leader('oo', function() require('mini.extra').pickers.oldfiles() end, 'Recent files')
nmap_leader('of', pick_current_directory_files, 'Files in current directory')

-- Search prefix (Emacs `my/search-prefix-map`) -------------------------------

nmap_leader('s/', '<Cmd>Pick grep_live<CR>', 'Ripgrep in project')
nmap_leader('sg', function()
  require('mini.pick').builtin.grep_live({ tool = 'git' })
end, 'Git grep')
nmap_leader('si', document_symbols, 'Document symbols (imenu)')
nmap_leader('sI', workspace_symbols, 'Workspace symbols (imenu multi)')
nmap_leader('sm', '<Cmd>AerialToggle<CR>', 'Toggle outline (Aerial)')
nmap_leader('s*', '<Cmd>Pick grep pattern="<cword>"<CR>', 'Grep symbol in project')

-- Editing prefix (Emacs `my/editing-prefix-map` + clipboard extras) ---------

nmap_leader('xc', toggle_current_line_comment, 'Toggle line comment')
xmap_leader('xc', toggle_visual_line_comments, 'Toggle selection line comments')
nmap_leader('xp', '"+p', 'Paste after from clipboard')
nmap_leader('xP', '"+P', 'Paste before from clipboard')
nmap_leader('xy', '"+y', 'Yank to clipboard')
nmap_leader('xY', '"+Y', 'Yank line to clipboard')
nmap_leader('xR', '"_d"+P', 'Replace with clipboard')
nmap_leader('x<', '<<', 'Shift line left')
nmap_leader('x>', '>>', 'Shift line right')
nmap_leader('x=', '=aF', 'Indent function', { remap = true })
xmap_leader('xp', '"+p', 'Paste after from clipboard')
xmap_leader('xP', '"+P', 'Paste before from clipboard')
xmap_leader('xy', '"+y', 'Yank to clipboard')
xmap_leader('xR', '"_d"+P', 'Replace with clipboard')

-- Git prefix ----------------------------------------------------------------
-- `gr`, `gp`, `gP`, `gi` live in plugin/35_links.lua; `gg`/`gs` in
-- plugin/40_plugins.lua.

nmap_leader('gc', '<Cmd>Pick git_files scope="modified"<CR>', 'Changed files')

-- Tasks prefix (Emacs `my/task-prefix-map`) ---------------------------------

nmap_leader('tt', function() org_action('agenda', 'v') end, 'Task overview agenda')
nmap_leader('ta', function() org_action('agenda', 'a') end, 'Org agenda (week/day)')
nmap_leader('tT', function() org_action('agenda') end, 'Org agenda dispatcher')
nmap_leader('tx', task_capture, 'Capture task')
nmap_leader('tc', function() org_action('capture') end, 'Capture (choose template)')
nmap_leader('tg', function() org_action('action', 'goto_heading') end, 'Go to heading in agenda files')
nmap_leader('tl', function() org_action('action', 'store_link') end, 'Store org link')
nmap_leader('tkg', function() org_action('action', 'clock_goto') end, 'Go to clocked task')
nmap_leader('tko', function() org_action('action', 'clock_out') end, 'Clock out')
nmap_leader('tkq', function() org_action('action', 'clock_cancel') end, 'Cancel clock')
nmap_leader('te', function() vim.cmd.edit(vim.fn.fnameescape(tasks_file())) end, 'Open tasks file')

-- Diagnostics prefix (Emacs `my/diagnostics-prefix-map`) -------------------

nmap_leader('dn', function() vim.diagnostic.jump({ count = 1 }) end, 'Next diagnostic')
nmap_leader('dp', function() vim.diagnostic.jump({ count = -1 }) end, 'Previous diagnostic')
nmap_leader('dl', '<Cmd>Pick diagnostic scope="all"<CR>', 'Project diagnostics')
nmap_leader('df', '<Cmd>Pick diagnostic scope="current"<CR>', 'Document diagnostics')

-- Window prefix (Emacs `my/window-prefix-map` + splits/moves) ---------------

nmap_leader('ww', '<Cmd>wincmd w<CR>', 'Next window')
nmap_leader('wv', '<Cmd>vsplit<CR>', 'Vertical split')
nmap_leader('ws', '<Cmd>split<CR>', 'Horizontal split')
nmap_leader('wh', '<Cmd>wincmd h<CR>', 'Focus left window')
nmap_leader('wj', '<Cmd>wincmd j<CR>', 'Focus lower window')
nmap_leader('wk', '<Cmd>wincmd k<CR>', 'Focus upper window')
nmap_leader('wl', '<Cmd>wincmd l<CR>', 'Focus right window')
nmap_leader('wq', '<Cmd>close<CR>', 'Close window')
nmap_leader('wo', '<Cmd>only<CR>', 'Only current window')
nmap_leader('wH', '<Cmd>wincmd H<CR>', 'Move window left')
nmap_leader('wJ', '<Cmd>wincmd J<CR>', 'Move window down')
nmap_leader('wK', '<Cmd>wincmd K<CR>', 'Move window up')
nmap_leader('wL', '<Cmd>wincmd L<CR>', 'Move window right')

-- Local-leader aliases (Emacs SPC l and C-c l) -----------------------------

vim.keymap.set('n', '<Leader>l', vim.g.maplocalleader, {
  remap = true,
  silent = true,
  desc = 'Local leader (filetype mappings)',
})
vim.keymap.set('n', '<C-c>l', vim.g.maplocalleader, {
  remap = true,
  silent = true,
  desc = 'Local leader (filetype mappings)',
})
vim.keymap.set('n', '<Leader>np', vim.g.mapleader .. 'p', {
  remap = true,
  silent = true,
  desc = 'Project commands',
})
-- stylua: ignore end
