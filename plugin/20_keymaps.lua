-- ┌─────────────────┐
-- │ Custom mappings │
-- └─────────────────┘
--
-- This file contains definitions of custom general and Leader mappings.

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

nmap('gw', function() MiniJump2d.start(MiniJump2d.builtin_opts.word_start) end, 'Jump to word')

-- Many general mappings are created by 'mini.basics'. See 'plugin/30_mini.lua'

-- stylua: ignore start
-- The next part (until `-- stylua: ignore end`) is aligned manually for easier
-- reading. Consider preserving this or remove `-- stylua` lines to autoformat.

-- Space mappings =============================================================

-- Leader/LocalLeader groups shown by mini.clue.
Config.leader_group_clues = {
  { mode = 'n', keys = '<Leader>g', desc = '+Git' },
  { mode = 'n', keys = '<Leader>l', desc = '+Other' },
  { mode = 'n', keys = '<Leader>m', desc = '+Compile' },
  { mode = 'n', keys = '<Leader>p', desc = '+Project' },
  { mode = 'n', keys = '<Leader>x', desc = '+Clipboard' },
  { mode = 'n', keys = '<Leader>j', desc = '+Jot' },
  { mode = 'n', keys = '<Leader>o', desc = '+Org' },
  { mode = 'n', keys = '<Leader>t', desc = '+Tasks' },
  { mode = 'n', keys = '<LocalLeader>d', desc = '+Debug' },
  { mode = 'n', keys = '<Leader>w', desc = '+Windows' },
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

local nmap_leader = function(key, rhs, desc)
  vim.keymap.set('n', '<Leader>' .. key, rhs, { desc = desc })
end
local xmap_leader = function(key, rhs, desc)
  vim.keymap.set('x', '<Leader>' .. key, rhs, { desc = desc })
end

local current_directory = function()
  local path = vim.api.nvim_buf_get_name(0)
  return path == '' and vim.fn.getcwd() or vim.fs.dirname(path)
end

local pick_current_directory_files = function()
  MiniPick.builtin.files(nil, { source = { cwd = current_directory() } })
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

-- Oil explorer mappings.
local project_root = function()
  return vim.fs.root(0, { '.git', 'Makefile' }) or vim.fn.getcwd()
end

local open_oil_root = function()
  require('oil').open(project_root())
end

local open_oil_parent = function()
  require('oil').open(current_directory())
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

nmap_leader('e', open_oil_root, 'Oil project root')
nmap_leader('.', '<Cmd>Oil %:p:h<CR>', 'Oil file directory')
nmap('-', open_oil_parent, 'Oil parent directory')

nmap_leader('f', '<Cmd>Pick files<CR>', 'Files at project root')
nmap_leader('F', pick_current_directory_files, 'Files in current directory')
nmap_leader('b', '<Cmd>Pick buffers<CR>', 'Buffers')
nmap_leader('gc', '<Cmd>Pick git_files scope="modified"<CR>', 'Changed files')
nmap_leader('J', '<Cmd>Pick list scope="jump"<CR>', 'Jumplist')
nmap_leader('s', '<Cmd>AerialToggle<CR>', 'Toggle outline')
nmap_leader('d', '<Cmd>Pick diagnostic scope="current"<CR>', 'Document diagnostics')
nmap_leader('D', '<Cmd>Pick diagnostic scope="all"<CR>', 'Workspace diagnostics')
nmap_leader('|', '<Cmd>vsplit<CR>', 'Vertical split')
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
nmap_leader('c', toggle_current_line_comment, 'Toggle line comment')
nmap_leader('xp', '"+p', 'Paste after from clipboard')
nmap_leader('xP', '"+P', 'Paste before from clipboard')
nmap_leader('xy', '"+y', 'Yank to clipboard')
nmap_leader('xY', '"+Y', 'Yank line to clipboard')
nmap_leader('xR', '"_d"+P', 'Replace with clipboard')
nmap_leader('/', '<Cmd>Pick grep_live<CR>', 'Ripgrep in project')
nmap_leader('?', '<Cmd>Pick commands<CR>', 'Command picker')
nmap_leader('*', '<Cmd>Pick grep pattern="<cword>"<CR>', 'Workspace grep current word')

-- Org: tasks and notes (mirrors the Emacs leader's task/notes submaps).
nmap_leader('tt', function() org_action('agenda') end, 'Open agenda')
nmap_leader('tx', function() org_action('capture', 't') end, 'Capture task')
nmap_leader('te', function() vim.cmd.edit(vim.fn.fnameescape(tasks_file())) end, 'Open tasks file')
nmap_leader('oo', function() org_action('agenda', 'v') end, 'Task overview agenda')
nmap_leader('jj', function() org_action('capture', 'n') end, 'Jot note')
nmap_leader('jJ', function() vim.cmd.edit(vim.fn.fnameescape(jots_file())) end, 'Open jots')
nmap_leader('je', function() require('oil').open(notes_directory()) end, 'Notes directory')
nmap_leader('jf', function() MiniPick.builtin.files(nil, { source = { cwd = notes_directory() } }) end, 'Find note')
nmap_leader('j/', function() MiniPick.builtin.grep_live(nil, { source = { cwd = notes_directory() } }) end, 'Ripgrep notes')

xmap_leader('c', toggle_visual_line_comments, 'Toggle selection line comments')
xmap_leader('xp', '"+p', 'Paste after from clipboard')
xmap_leader('xP', '"+P', 'Paste before from clipboard')
xmap_leader('xy', '"+y', 'Yank to clipboard')
xmap_leader('xR', '"_d"+P', 'Replace with clipboard')
