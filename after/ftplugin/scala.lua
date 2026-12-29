-- Scala REPL interaction (iron.nvim).
--
-- All mappings are buffer-local and live under the local leader (`,`):
--   <LocalLeader>a   alternate source/test file
--   <LocalLeader>t   run current test target (sbt testOnly)
--   <LocalLeader>r*  REPL lifecycle
--   <LocalLeader>e*  send code to the REPL

local function core() return require('iron.core') end
local function scala_repl() return require('scala_repl') end

local function map(mode, lhs, rhs, desc)
  vim.keymap.set(mode, '<LocalLeader>' .. lhs, rhs, { buffer = true, desc = desc })
end

-- Language helpers -----------------------------------------------------------

map('n', 'a', function() vim.cmd('Other') end, 'Alternate file')
map('n', 't', function() require('scala_test').test_current() end, 'Run current test target')

-- REPL lifecycle -------------------------------------------------------------

map('n', 'rw', function() core().repl_for(vim.bo.filetype) end, 'Toggle Scala REPL')
map('n', 'rf', function() core().focus_on(vim.bo.filetype) end, 'Focus Scala REPL')
map('n', 'rh', function() core().hide_repl(vim.bo.filetype) end, 'Hide Scala REPL')
map('n', 'rR', function() core().repl_restart() end, 'Restart Scala REPL')
map('n', 'ri', function() core().send(nil, string.char(3)) end, 'Interrupt Scala REPL')
map('n', 'rc', function() core().send(nil, string.char(12)) end, 'Clear Scala REPL')
map('n', 'rq', function() core().close_repl(vim.bo.filetype) end, 'Close Scala REPL')

-- Send code ------------------------------------------------------------------

map('n', 'ee', function() scala_repl().send_definition() end, 'Send definition to REPL')
map('n', 'eb', function() scala_repl().send_block() end, 'Send block to REPL')
map('n', 'es', function() scala_repl().send_last_statement() end, 'Send last statement to REPL')
map('n', 'el', function() core().send_line() end, 'Send line to REPL')
map('n', 'ef', function() core().send_file() end, 'Send buffer to REPL')
map('n', 'ep', function() core().send_paragraph() end, 'Send paragraph to REPL')
map('n', 'em', function() core().run_motion('send_motion') end, 'Send motion to REPL')
map('n', 'eu', function() core().send_until_cursor() end, 'Send until cursor to REPL')

map('x', 'er', function() core().visual_send() end, 'Send selection to REPL')
