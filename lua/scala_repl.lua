-- Scala REPL helpers for iron.nvim.
--
-- Picks an sbt-based console when the buffer is in an sbt project, and provides
-- tree-sitter based "send definition/block/last statement" helpers.

local M = {}

local function notify(msg, level)
  vim.notify('scala-repl: ' .. msg, level or vim.log.levels.WARN)
end

local function is_file(path)
  return vim.fn.filereadable(path) == 1
end

local function shell_command(cwd, argv)
  local quoted = {}
  for _, arg in ipairs(argv) do
    quoted[#quoted + 1] = vim.fn.shellescape(arg)
  end
  local script = 'cd ' .. vim.fn.shellescape(cwd) .. ' && exec ' .. table.concat(quoted, ' ')
  return { 'sh', '-c', script }
end

local function buffer_directory(bufnr)
  local name = vim.api.nvim_buf_get_name(bufnr or 0)
  if name == '' then return vim.fn.getcwd() end
  return vim.fs.dirname(vim.fs.normalize(name))
end

local function sbt_root(start_dir)
  local dir = start_dir
  while dir and dir ~= '' do
    if is_file(vim.fs.joinpath(dir, 'build.sbt')) or is_file(vim.fs.joinpath(dir, 'project', 'build.properties')) then
      return dir
    end
    local parent = vim.fs.dirname(dir)
    if parent == dir then break end
    dir = parent
  end
  return nil
end

--- Find an appropriate Scala REPL command for a buffer.
--- Suitable for `repl_definition.scala.command` in iron.nvim.
---@param meta table iron.nvim metadata (`meta.current_bufnr`)
---@return string[] command argv
function M.console_command(meta)
  local start_dir = buffer_directory(meta and meta.current_bufnr)
  local root = sbt_root(start_dir)
  if root then return shell_command(root, { 'sbt', 'console' }) end
  if vim.fn.executable('scala') == 1 then return shell_command(start_dir, { 'scala' }) end
  if vim.fn.executable('scala-cli') == 1 then return shell_command(start_dir, { 'scala-cli', 'repl', '.' }) end
  return shell_command(start_dir, { 'sbt', 'console' })
end

-- Tree-sitter helpers --------------------------------------------------------

local function parse(bufnr)
  local ok, parser = pcall(vim.treesitter.get_parser, bufnr, 'scala')
  if not ok or not parser then return nil end
  local parsed_ok, trees = pcall(function() return parser:parse() end)
  if not parsed_ok or not trees or not trees[1] then return nil end
  return trees[1]:root()
end

local function node_at_cursor(bufnr)
  if not parse(bufnr) then return nil end
  return vim.treesitter.get_node({ bufnr = bufnr, lang = 'scala' })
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
  ['function_definition'] = true,
  ['class_definition'] = true,
  ['object_definition'] = true,
  ['trait_definition'] = true,
  ['enum_definition'] = true,
  ['given_definition'] = true,
  ['val_definition'] = true,
  ['var_definition'] = true,
  ['type_definition'] = true,
  ['extension_definition'] = true,
}

--- Send the enclosing Scala definition.
function M.send_definition()
  local bufnr = vim.api.nvim_get_current_buf()
  local node = node_at_cursor(bufnr)
  local definition = node and find_ancestor(node, definition_nodes)
  if not definition then
    notify('Not inside a Scala definition')
    return
  end
  send_lines(node_lines(definition, bufnr))
end

local block_nodes = {
  ['block'] = true,
  ['if_expression'] = true,
  ['match_expression'] = true,
  ['for_expression'] = true,
  ['while_expression'] = true,
  ['try_expression'] = true,
  ['case_clause'] = true,
  ['function_definition'] = true,
  ['class_definition'] = true,
  ['object_definition'] = true,
  ['trait_definition'] = true,
}

--- Send the enclosing Scala block.
function M.send_block()
  local bufnr = vim.api.nvim_get_current_buf()
  local node = node_at_cursor(bufnr)
  local block = node and find_ancestor(node, block_nodes)
  if not block then
    notify('Not inside a Scala block')
    return
  end
  send_lines(node_lines(block, bufnr))
end

local statement_containers = {
  ['compilation_unit'] = true,
  ['template_body'] = true,
  ['block'] = true,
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

--- Send the Scala statement preceding the cursor.
function M.send_last_statement()
  local bufnr = vim.api.nvim_get_current_buf()
  if not parse(bufnr) then
    notify('Scala tree-sitter parser is not available', vim.log.levels.ERROR)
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
    lang = 'scala',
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
