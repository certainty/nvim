-- Go build/test/run helpers.
--
-- All mappings are buffer-local and live under the local leader (`,`):
--   <LocalLeader>a   alternate source/test file
--   <LocalLeader>b   build current package
--   <LocalLeader>t   run tests in current package
--   <LocalLeader>T   run test/benchmark/example under cursor
--   <LocalLeader>r   run current main package

local function map(mode, lhs, rhs, desc)
  vim.keymap.set(mode, '<LocalLeader>' .. lhs, rhs, { buffer = true, desc = desc })
end

map('n', 'a', function() vim.cmd('Other') end, 'Alternate source/test file')
map('n', 'b', function() require('go_tools').build_current() end, 'Build current package')
map('n', 't', function() require('go_tools').test_current() end, 'Run package tests')
map('n', 'T', function() require('go_tools').test_at_cursor() end, 'Run test under cursor')
map('n', 'r', function() require('go_tools').run_current() end, 'Run main package')
