-- Keep the Neovim environment in sync with mise when the project directory
-- changes. Shells with `mise activate` handle this at the shell prompt, but
-- changing directory inside Neovim does not trigger shell hooks.
--
-- This uses `mise hook-env` (the same command the shell hook uses), applies
-- only the exported/unset variables, and fails silently on mise errors so an
-- untrusted/missing/broken mise setup cannot break Neovim.

local M = {}

local last_dir = nil
local did_setup = false

local function debug(msg)
  if Config.mise_debug then
    vim.notify('mise: ' .. msg, vim.log.levels.DEBUG)
  end
end

local function mise_executable()
  local exe = vim.env.__MISE_EXE or 'mise'
  if vim.fn.executable(exe) == 1 then return exe end
  if vim.fn.executable('mise') == 1 then return 'mise' end
  return nil
end

---Sync mise environment for `dir`. Returns true when it changed/applied env.
---On any error it leaves `vim.env` untouched and returns false.
---@param dir string?
---@return boolean
function M.sync(dir)
  dir = vim.fs.normalize(dir or vim.fn.getcwd())
  if dir == last_dir then return false end
  if vim.fn.isdirectory(dir) == 0 then return false end

  local mise = mise_executable()
  if not mise or vim.fn.executable('bash') == 0 then return false end

  local ok, result = pcall(function()
    local hook = vim.system({ mise, 'hook-env', '-s', 'bash', '-C', dir }, {
      cwd = dir,
      text = true,
    }):wait(2000)
    if hook.code ~= 0 or not hook.stdout or hook.stdout == '' then
      debug('hook-env failed: ' .. tostring(hook.stderr or ''))
      return false
    end

    local set_keys, unset_keys = {}, {}
    for line in hook.stdout:gmatch('[^\r\n]+') do
      local unset = line:match('^unset%s+([%w_]+)')
      if unset then
        unset_keys[unset] = true
      end
      local export = line:match('^export%s+([%w_]+)=')
      if export then
        set_keys[export] = true
      end
    end

    if next(set_keys) == nil and next(unset_keys) == nil then
      last_dir = dir
      return false
    end

    local eval = vim.system({
      'bash',
      '-c',
      'eval "$1" >/dev/null 2>&1; env -0',
      '_',
      hook.stdout,
    }, {
      cwd = dir,
      text = false,
    }):wait(2000)
    if eval.code ~= 0 or not eval.stdout then
      debug('hook-env evaluation failed')
      return false
    end

    local env = {}
    for entry in eval.stdout:gmatch('([^%z]+)') do
      local name, value = entry:match('^([^=]+)=(.*)$')
      if name then env[name] = value end
    end

    for name in pairs(unset_keys) do
      if vim.env[name] ~= nil then vim.env[name] = nil end
    end
    for name in pairs(set_keys) do
      local value = env[name]
      if value ~= nil then vim.env[name] = value end
    end

    last_dir = dir
    return true
  end)

  if not ok then
    debug('sync error: ' .. tostring(result))
    return false
  end
  return result
end

function M.setup()
  if did_setup then return end
  did_setup = true

  vim.api.nvim_create_autocmd('DirChanged', {
    group = vim.api.nvim_create_augroup('MiseEnvSync', { clear = true }),
    callback = function(ev) M.sync(ev.cwd or vim.fn.getcwd()) end,
    desc = 'Sync mise environment after directory change',
  })
end

return M
