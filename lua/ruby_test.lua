-- Run the current Ruby test file (RSpec or Minitest) through compilation mode.

local M = {}

local function notify(msg, level)
  vim.notify('ruby-test: ' .. msg, level or vim.log.levels.WARN)
end

local function is_file(path)
  return vim.fn.filereadable(path) == 1
end

local function is_dir(path)
  return vim.fn.isdirectory(path) == 1
end

local function join(...)
  return vim.fs.joinpath(...)
end

local function file_lines(path)
  if not is_file(path) then return nil end
  local ok, lines = pcall(vim.fn.readfile, path)
  if not ok then return nil end
  return lines
end

local function file_has_pattern(path, pattern)
  local lines = file_lines(path)
  if not lines then return false end
  for _, line in ipairs(lines) do
    if line:match(pattern) then return true end
  end
  return false
end

local function project_root(file)
  local dir = vim.fs.dirname(file)
  while dir and dir ~= '' do
    for _, marker in ipairs({ '.git', 'Gemfile', 'Gemfile.lock', 'Rakefile', 'config/application.rb' }) do
      local path = join(dir, marker)
      if is_file(path) or is_dir(path) then return dir end
    end
    if #vim.fn.globpath(dir, '*.gemspec', false, true) > 0 then return dir end
    local parent = vim.fs.dirname(dir)
    if not parent or parent == dir then break end
    dir = parent
  end
  return vim.fn.getcwd()
end

local function relative_path(file, root)
  local path = vim.fs.normalize(file)
  local base = vim.fs.normalize(root)
  local prefix = base == '/' and '/' or (base:gsub('/+$', '') .. '/')
  if vim.startswith(path, prefix) then return path:sub(#prefix + 1) end
  return path
end

local function under_dir(rel, dir)
  return rel:match('^' .. dir .. '/') or rel:match('/' .. dir .. '/')
end

local function detect_framework(file, root, rel)
  local lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
  local buffer_rspec, buffer_minitest = false, false
  for _, line in ipairs(lines) do
    if
      line:match('RSpec%.')
      or line:match('^%s*require%s*%(?%s*[\'"]rspec')
      or line:match('^%s*require%s*%(?%s*[\'"]spec_helper')
      or line:match('^%s*require%s*%(?%s*[\'"]rails_helper')
    then
      buffer_rspec = true
    end
    if
      line:match('Minitest::')
      or line:match('^%s*require%s*%(?%s*[\'"]minitest')
      or line:match('<%s*ActiveSupport::TestCase')
      or line:match('<%s*ActionDispatch::IntegrationTest')
      or line:match('^%s*def%s+test_')
    then
      buffer_minitest = true
    end
  end

  local name = vim.fs.basename(file)
  local path_rspec = under_dir(rel, 'spec') or name:match('_spec%.rb$') ~= nil
  local path_minitest = under_dir(rel, 'test') or name:match('_test%.rb$') ~= nil or name:match('^test_.*%.rb$') ~= nil
  local is_test = buffer_rspec or buffer_minitest or path_rspec or path_minitest

  local framework
  if buffer_rspec and not buffer_minitest then
    framework = 'rspec'
  elseif buffer_minitest and not buffer_rspec then
    framework = 'minitest'
  elseif path_rspec and not path_minitest then
    framework = 'rspec'
  elseif path_minitest and not path_rspec then
    framework = 'minitest'
  end

  if not framework then
    local gemfile = join(root, 'Gemfile')
    local rspec_gem = file_has_pattern(gemfile, '^%s*gem%s*%(?%s*[\'"]rspec')
    local minitest_gem = file_has_pattern(gemfile, '^%s*gem%s*%(?%s*[\'"]minitest')
    if rspec_gem and not minitest_gem then
      framework = 'rspec'
    elseif minitest_gem and not rspec_gem then
      framework = 'minitest'
    end
  end

  if not framework then
    if is_file(join(root, '.rspec')) or is_file(join(root, 'spec', 'spec_helper.rb')) then
      framework = 'rspec'
    elseif is_file(join(root, 'test', 'test_helper.rb')) then
      framework = 'minitest'
    end
  end

  if not framework then
    local lockfile = join(root, 'Gemfile.lock')
    if
      file_has_pattern(lockfile, '^%s*rspec%-core%s')
      or file_has_pattern(lockfile, '^%s*rspec%-rails%s')
      or file_has_pattern(lockfile, '^%s*rspec%s')
    then
      framework = 'rspec'
    elseif file_has_pattern(lockfile, '^%s*minitest%s') then
      framework = 'minitest'
    end
  end

  if not framework then
    local has_spec = is_dir(join(root, 'spec'))
    local has_test = is_dir(join(root, 'test'))
    if has_spec and not has_test then
      framework = 'rspec'
    elseif has_test and not has_spec then
      framework = 'minitest'
    end
  end

  if not framework and (is_file(join(root, 'bin', 'rails')) or is_file(join(root, 'config', 'application.rb'))) then
    framework = 'minitest'
  end

  framework = framework or 'rspec'
  return framework, is_test
end

local function shell_arg(value)
  if value:match('^[%w%._/%-]+$') then return value end
  return vim.fn.shellescape(value)
end

local function rspec_command(root, rel)
  local prefix = (is_file(join(root, 'Gemfile')) or is_file(join(root, 'Gemfile.lock'))) and 'bundle exec ' or ''
  return prefix .. 'rspec ' .. shell_arg(rel)
end

local function minitest_command(root, rel)
  local rails = is_file(join(root, 'bin', 'rails')) or is_file(join(root, 'config', 'application.rb'))
  if rails then
    local bin = join(root, 'bin', 'rails')
    if is_file(bin) and vim.fn.executable(bin) == 1 then
      return 'bin/rails test ' .. shell_arg(rel)
    end
    local prefix = is_file(join(root, 'Gemfile')) and 'bundle exec ' or ''
    return prefix .. 'rails test ' .. shell_arg(rel)
  end

  local prefix = (is_file(join(root, 'Gemfile')) or is_file(join(root, 'Gemfile.lock'))) and 'bundle exec ruby' or 'ruby'
  local load_path = is_dir(join(root, 'test')) and ' -Itest' or ''
  return prefix .. load_path .. ' ' .. shell_arg(rel)
end

--- Run the current Ruby test file with RSpec or Minitest.
function M.test_current()
  local file = vim.api.nvim_buf_get_name(0)
  if file == '' then
    notify('Buffer has no file name')
    return
  end
  file = vim.fs.normalize(file)
  local root = project_root(file)
  local rel = relative_path(file, root)
  local framework, is_test = detect_framework(file, root, rel)
  if not is_test then
    notify('Not a Ruby test file (expected spec/, test/, *_spec.rb, or *_test.rb)')
    return
  end

  local cmd = framework == 'rspec' and rspec_command(root, rel) or minitest_command(root, rel)
  require('compilation').test(cmd, root)
end

return M
