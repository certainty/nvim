-- Ruby REPL interaction (iron.nvim).
--
-- All mappings are buffer-local and live under the local leader (`,`):
--   <LocalLeader>a   alternate source/test file
--   <LocalLeader>t   run current test file (RSpec or Minitest)
--   <LocalLeader>r*  REPL lifecycle
--   <LocalLeader>e*  send code to the REPL

local function core() return require('iron.core') end
local function ruby_repl() return require('ruby_repl') end

local function map(mode, lhs, rhs, desc)
  vim.keymap.set(mode, '<LocalLeader>' .. lhs, rhs, { buffer = true, desc = desc })
end

-- Language helpers -----------------------------------------------------------

map('n', 'a', function() vim.cmd('Other') end, 'Alternate file')
map('n', 't', function() require('ruby_test').test_current() end, 'Run current test file')

-- REPL lifecycle -------------------------------------------------------------

map('n', 'rw', function() core().repl_for(vim.bo.filetype) end, 'Toggle Ruby REPL')
map('n', 'rf', function() core().focus_on(vim.bo.filetype) end, 'Focus Ruby REPL')
map('n', 'rh', function() core().hide_repl(vim.bo.filetype) end, 'Hide Ruby REPL')
map('n', 'rR', function() core().repl_restart() end, 'Restart Ruby REPL')
map('n', 'ri', function() core().send(nil, string.char(3)) end, 'Interrupt Ruby REPL')
map('n', 'rc', function() core().send(nil, string.char(12)) end, 'Clear Ruby REPL')
map('n', 'rq', function() core().close_repl(vim.bo.filetype) end, 'Close Ruby REPL')

-- Send code ------------------------------------------------------------------

map('n', 'ee', function() ruby_repl().send_definition() end, 'Send definition to REPL')
map('n', 'eb', function() ruby_repl().send_block() end, 'Send block to REPL')
map('n', 'es', function() ruby_repl().send_last_statement() end, 'Send last statement to REPL')
map('n', 'el', function() core().send_line() end, 'Send line to REPL')
map('n', 'ef', function() core().send_file() end, 'Send buffer to REPL')
map('n', 'ep', function() core().send_paragraph() end, 'Send paragraph to REPL')
map('n', 'em', function() core().run_motion('send_motion') end, 'Send motion to REPL')
map('n', 'eu', function() core().send_until_cursor() end, 'Send until cursor to REPL')

map('x', 'er', function() core().visual_send() end, 'Send selection to REPL')
