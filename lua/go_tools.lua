-- Go build/test/run helpers for compilation mode.

local M = {}

local function notify(msg, level)
  vim.notify('go: ' .. msg, level or vim.log.levels.WARN)
end

local function is_file(path)
  return vim.fn.filereadable(path) == 1
end

local function join(...)
  return vim.fs.joinpath(...)
end

local function shell_arg(value)
  if value:match('^[%w%._/%-]+$') then return value end
  return vim.fn.shellescape(value)
end

local function buffer_file()
  local name = vim.api.nvim_buf_get_name(0)
  if name == '' then return nil end
  return vim.fs.normalize(name)
end

local function module_root(file)
  local dir = vim.fs.dirname(file)
  while dir and dir ~= '' do
    if is_file(join(dir, 'go.mod')) then return dir end
    local parent = vim.fs.dirname(dir)
    if not parent or parent == dir then break end
    dir = parent
  end
  return vim.fs.normalize(vim.fs.root(0, { '.git' }) or vim.fn.getcwd())
end

local function package_pattern(root, file)
  local base = vim.fs.normalize(root)
  local prefix = base == '/' and '/' or (base:gsub('/+$', '') .. '/')
  local dir = vim.fs.normalize(vim.fs.dirname(file))
  if dir == base then return '.' end
  if vim.startswith(dir, prefix) then return './' .. dir:sub(#prefix + 1) end
  return dir
end

local function current_context()
  local file = buffer_file()
  if not file then
    notify('Buffer has no file name')
    return nil
  end
  local root = module_root(file)
  return { root = root, pkg = package_pattern(root, file), file = file }
end

local function is_main_package()
  for _, line in ipairs(vim.api.nvim_buf_get_lines(0, 0, -1, false)) do
    if line:match('^%s*package%s+main%s*$') then return true end
  end
  return false
end

local function test_function_at_cursor()
  local ok, parser = pcall(vim.treesitter.get_parser, 0, 'go')
  if not ok or not parser then return nil end
  local parsed_ok, trees = pcall(function() return parser:parse() end)
  if not parsed_ok or not trees or not trees[1] then return nil end
  local cursor = vim.api.nvim_win_get_cursor(0)
  local row, col = cursor[1] - 1, cursor[2]
  local node = trees[1]:root():named_descendant_for_range(row, col, row, col)
  while node do
    if node:type() == 'function_declaration' then
      local name_node = node:field('name')[1]
      if not name_node then return nil end
      local name = vim.treesitter.get_node_text(name_node, 0)
      if name:match('^Test') or name:match('^Benchmark') or name:match('^Example') or name:match('^Fuzz') then
        return name
      end
      return nil
    end
    node = node:parent()
  end
  return nil
end

--- Build the package containing the current buffer.
function M.build_current()
  local ctx = current_context()
  if not ctx then return end
  require('compilation').compile('go build -o /dev/null ' .. shell_arg(ctx.pkg), ctx.root)
end

--- Run all tests in the package containing the current buffer.
function M.test_current()
  local ctx = current_context()
  if not ctx then return end
  require('compilation').test('go test ' .. shell_arg(ctx.pkg), ctx.root)
end

--- Run the Go test/benchmark/example function containing the cursor.
function M.test_at_cursor()
  local ctx = current_context()
  if not ctx then return end
  local name = test_function_at_cursor()
  if not name then
    notify('Not inside a Go test, benchmark, example, or fuzz function')
    return
  end
  local pattern = '^' .. name .. '$'
  require('compilation').test(
    'go test -run ' .. vim.fn.shellescape(pattern) .. ' ' .. shell_arg(ctx.pkg),
    ctx.root
  )
end

--- Run the main package containing the current buffer.
function M.run_current()
  local ctx = current_context()
  if not ctx then return end
  if not is_main_package() then
    notify('Current package is not package main')
    return
  end
  require('compilation').compile('go run ' .. shell_arg(ctx.pkg), ctx.root)
end

return M
