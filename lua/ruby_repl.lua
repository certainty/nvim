-- Ruby REPL helpers for iron.nvim.
--
-- Mirrors the Emacs inf-ruby workflow: project-aware console detection
-- (Rails/Hanami/gems/bundler) plus tree-sitter based "send definition",
-- "send block", and "send last statement".

local M = {}

local function notify(msg, level)
  vim.notify('ruby-repl: ' .. msg, level or vim.log.levels.WARN)
end

local function path_join(...)
  return vim.fs.joinpath(...)
end

local function is_file(path)
  return vim.fn.filereadable(path) == 1
end

local function is_dir(path)
  return vim.fn.isdirectory(path) == 1
end

local function file_lines(path)
  if not is_file(path) then return nil end
  local ok, lines = pcall(vim.fn.readfile, path)
  if not ok then return nil end
  return lines
end

local function file_has_line(path, pattern)
  local lines = file_lines(path)
  if not lines then return false end
  for _, line in ipairs(lines) do
    if line:match(pattern) then return true end
  end
  return false
end

local function shell_command(cwd, argv)
  local quoted = {}
  for _, arg in ipairs(argv) do
    quoted[#quoted + 1] = vim.fn.shellescape(arg)
  end
  local script = 'cd ' .. vim.fn.shellescape(cwd) .. ' && exec ' .. table.concat(quoted, ' ')
  return { 'sh', '-c', script }
end

local function gemspec_console(dir)
  local gemspecs = vim.fn.globpath(dir, '*.gemspec', false, true)
  if #gemspecs == 0 or not is_dir(path_join(dir, 'lib')) then return nil end

  local argv = {}
  if is_file(path_join(dir, 'Gemfile')) then
    vim.list_extend(argv, { 'bundle', 'exec' })
  end
  vim.list_extend(argv, { 'irb', '-I', 'lib' })

  local name
  local content = table.concat(file_lines(gemspecs[1]) or {}, '\n')
  name = content:match('%.name%s*=%s*[\'"]([^\'"]+)[\'"]')
  if name then
    local feature = name:gsub('-', '/')
    if is_file(path_join(dir, 'lib', feature .. '.rb')) then
      vim.list_extend(argv, { '-r', feature })
      return shell_command(dir, argv)
    end
  end

  for _, file in ipairs(vim.fn.globpath(path_join(dir, 'lib'), '*.rb', false, true)) do
    local base = vim.fs.basename(file):gsub('%.rb$', '')
    vim.list_extend(argv, { '-r', base })
  end
  return shell_command(dir, argv)
end

-- Pick the console command for the directory `dir`, or nil if no known
-- project marker is present there (in the same order as inf-ruby).
local function console_in_dir(dir)
  local function exists(rel) return is_file(path_join(dir, rel)) end

  -- Rails
  if exists('bin/rails') or exists('script/rails') then
    local binstub = exists('bin/rails') and 'bin/rails' or 'script/rails'
    return shell_command(dir, { binstub, 'console' })
  end

  -- Hanami
  if file_has_line(path_join(dir, 'config.ru'), 'run%s+Hanami%.app') then
    local argv = {}
    if exists('Gemfile') then vim.list_extend(argv, { 'bundle', 'exec' }) end
    vim.list_extend(argv, { 'hanami', 'console' })
    return shell_command(dir, argv)
  end

  -- Project-provided console script
  if exists('Gemfile.lock') then
    if exists('bin/console') then
      return shell_command(dir, { 'bundle', 'exec', 'bin/console' })
    elseif exists('console.rb') then
      return shell_command(dir, { 'bundle', 'exec', 'ruby', 'console.rb' })
    elseif exists('console') then
      return shell_command(dir, { 'bundle', 'exec', 'console' })
    end
  end

  -- Gem
  local gem_console = gemspec_console(dir)
  if gem_console then return gem_console end

  -- Rack console
  if file_has_line(path_join(dir, 'Gemfile.lock'), '^%s+racksh%s') then
    return shell_command(dir, { 'bundle', 'exec', 'racksh' })
  end

  -- Bundler project
  if exists('Gemfile') then
    if file_has_line(path_join(dir, 'Gemfile'), '^%s*gem%s*[\'"]pry[\'"]') then
      return shell_command(dir, { 'bundle', 'exec', 'pry' })
    end
    return shell_command(dir, { 'bundle', 'console' })
  end

  return nil
end

local function buffer_directory(bufnr)
  local name = vim.api.nvim_buf_get_name(bufnr or 0)
  if name == '' then return vim.fn.getcwd() end
  return vim.fs.dirname(vim.fs.normalize(name))
end

--- Find an appropriate Ruby console command for a buffer.
--- Suitable for `repl_definition.ruby.command` in iron.nvim.
---@param meta table iron.nvim metadata (`meta.current_bufnr`)
---@return string[] command argv
function M.console_command(meta)
  local dir = buffer_directory(meta and meta.current_bufnr)
  while dir and dir ~= '' do
    local cmd = console_in_dir(dir)
    if cmd then return cmd end
    local parent = vim.fs.dirname(dir)
    if parent == dir then break end
    dir = parent
  end
  return shell_command(buffer_directory(meta and meta.current_bufnr), { 'irb' })
end

-- Tree-sitter helpers --------------------------------------------------------

local function parse(bufnr)
  local ok, parser = pcall(vim.treesitter.get_parser, bufnr, 'ruby')
  if not ok or not parser then return nil end
  local parsed_ok, trees = pcall(function() return parser:parse() end)
  if not parsed_ok or not trees or not trees[1] then return nil end
  return trees[1]:root()
end

local function node_at_cursor(bufnr)
  if not parse(bufnr) then return nil end
  return vim.treesitter.get_node({ bufnr = bufnr, lang = 'ruby' })
end

local function find_ancestor(node, types)
  while node do
    if types[node:type()] then return node end
    node = node:parent()
  end
  return nil
end

local function node_lines(node, bufnr)
  local text = vim.treesitter.get_node_text(node, bufnr)
  return vim.split(text, '\n', { plain = true })
end

local function send_lines(lines)
  if not lines or #lines == 0 then return end
  require('iron.core').send(vim.bo.filetype, lines)
end

local definition_nodes = {
  method = true,
  singleton_method = true,
  class = true,
  module = true,
}

-- Header of a `class`/`module` node, including multiline superclass clauses,
-- but excluding the body.
local function header_text(node, bufnr)
  local start_row, start_col = node:start()
  local body
  for child in node:iter_children() do
    if child:named() and child:type() == 'body_statement' then
      body = child
      break
    end
  end

  if not body then
    return vim.trim(vim.treesitter.get_node_text(node, bufnr))
  end

  local end_row, end_col = body:start()
  if end_row == start_row then
    local line = vim.api.nvim_buf_get_lines(bufnr, start_row, start_row + 1, false)[1] or ''
    local header = line:sub(start_col + 1, math.max(start_col, end_col))
    return vim.trim(header):gsub('[;%s]+$', '')
  end

  local lines = vim.api.nvim_buf_get_lines(bufnr, start_row, end_row, false)
  return vim.trim(table.concat(lines, '\n'))
end

--- Send the enclosing Ruby definition. Enclosing class/module headers and
--- closing `end`s are included so methods evaluate in the right namespace.
function M.send_definition()
  local bufnr = vim.api.nvim_get_current_buf()
  local node = node_at_cursor(bufnr)
  local definition = node and find_ancestor(node, definition_nodes)
  if not definition then
    notify('Not inside a Ruby definition')
    return
  end

  local ancestors = {}
  local parent = definition:parent()
  while parent do
    local kind = parent:type()
    if kind == 'class' or kind == 'module' then
      ancestors[#ancestors + 1] = parent
    end
    parent = parent:parent()
  end

  local chunks = {}
  for i = #ancestors, 1, -1 do
    local header = header_text(ancestors[i], bufnr)
    if header ~= '' then chunks[#chunks + 1] = header end
  end
  chunks[#chunks + 1] = vim.treesitter.get_node_text(definition, bufnr)
  for _ = 1, #ancestors do chunks[#chunks + 1] = 'end' end

  send_lines(vim.split(table.concat(chunks, '\n'), '\n', { plain = true }))
end

local block_nodes = {
  ['do_block'] = true,
  ['block'] = true,
  ['if'] = true,
  ['unless'] = true,
  ['case'] = true,
  ['while'] = true,
  ['until'] = true,
  ['for'] = true,
  ['begin'] = true,
  ['method'] = true,
  ['singleton_method'] = true,
  ['class'] = true,
  ['module'] = true,
}

--- Send the enclosing Ruby block (method, class, loop, conditional, do/end, ...).
function M.send_block()
  local bufnr = vim.api.nvim_get_current_buf()
  local node = node_at_cursor(bufnr)
  local block = node and find_ancestor(node, block_nodes)
  if not block then
    notify('Not inside a Ruby block')
    return
  end
  send_lines(node_lines(block, bufnr))
end

local statement_containers = {
  ['program'] = true,
  ['body_statement'] = true,
  ['then'] = true,
  ['else'] = true,
  ['elsif'] = true,
  ['when'] = true,
  ['in'] = true,
  ['rescue'] = true,
  ['ensure'] = true,
  ['begin'] = true,
}

local function previous_non_whitespace(lines, row, col)
  local r, c = row, col - 1
  while r >= 0 do
    local line = lines[r + 1] or ''
    if c >= #line then c = #line - 1 end
    while c >= 0 do
      local ch = line:sub(c + 1, c + 1)
      if ch ~= ' ' and ch ~= '\t' and ch ~= '\r' then return r, c end
      c = c - 1
    end
    r = r - 1
    if r >= 0 then c = #(lines[r + 1] or '') - 1 end
  end
  return nil
end

--- Send the statement preceding the cursor (inf-ruby's ruby-send-last-stmt).
function M.send_last_statement()
  local bufnr = vim.api.nvim_get_current_buf()
  if not parse(bufnr) then
    notify('Ruby tree-sitter parser is not available', vim.log.levels.ERROR)
    return
  end

  local cursor = vim.api.nvim_win_get_cursor(0)
  local lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
  local row, col = previous_non_whitespace(lines, cursor[1] - 1, cursor[2])
  if not row then
    notify('No preceding statement')
    return
  end

  local node = vim.treesitter.get_node({
    bufnr = bufnr,
    pos = { row, col },
    lang = 'ruby',
    ignore_injections = true,
  })
  if not node then
    notify('No preceding statement')
    return
  end

  local statement = node
  while statement and statement:parent() do
    if statement_containers[statement:parent():type()] then break end
    statement = statement:parent()
  end
  if not statement then
    notify('No preceding statement')
    return
  end

  send_lines(node_lines(statement, bufnr))
end

return M
