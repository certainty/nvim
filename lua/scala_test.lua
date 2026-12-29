-- Run the Scala test target for the current buffer (port of Emacs +scala-test-only).

local M = {}

local function project_root()
  return vim.fs.normalize(vim.fs.root(0, { '.git', 'build.sbt' }) or vim.fn.getcwd())
end

local function top_level_name(lines)
  local first
  for _, line in ipairs(lines) do
    local name = line:match('^%s*case%s+class%s+([%w_][%w_0-9]*)')
      or line:match('^%s*class%s+([%w_][%w_0-9]*)')
      or line:match('^%s*object%s+([%w_][%w_0-9]*)')
      or line:match('^%s*trait%s+([%w_][%w_0-9]*)')
    if name then
      if line:match('extends.*Specification') then return name end
      first = first or name
    end
  end
  return first or vim.fn.expand('%:t:r')
end

local function package_name(lines)
  local path = vim.api.nvim_buf_get_name(0)
  local root = project_root()
  if path ~= '' and vim.startswith(vim.fs.normalize(path), root .. '/') then
    local rel = vim.fs.normalize(path):sub(#root + 2)
    local dir = rel:match('^src/test/scala/(.+)/[^/]+%.scala$')
      or rel:match('^src/it/scala/(.+)/[^/]+%.scala$')
    if dir then return dir:gsub('/', '.') end
  end
  for _, line in ipairs(lines) do
    local pkg = line:match('^%s*package%s+([%w_.]+)')
    if pkg then return pkg end
  end
  return nil
end

--- Run sbt testOnly for the current Scala test target.
function M.test_current()
  local lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
  local name = top_level_name(lines)
  local pkg = package_name(lines)
  local target = pkg and (pkg .. '.' .. name) or name
  require('compilation').compile('sbt ' .. vim.fn.shellescape('testOnly ' .. target))
end

return M
