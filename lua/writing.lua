-- Writing helpers for Markdown, Org, and plain text buffers.
--
-- Provides a buffer-local distraction-free mode (hides UI chrome, wraps lines,
-- enables spell checking, and disables completion) plus toggles for spell and
-- grammar checking. Grammar checking uses Harper (`harper-ls`) on demand.

local M = {}

local grammar_lsp = 'harper_ls'

local function notify(msg, level)
  vim.notify('Writing: ' .. msg, level or vim.log.levels.INFO)
end

local function spell_lang()
  local lang = Config.spelllang
  if type(lang) == 'table' then return table.concat(lang, ',') end
  return type(lang) == 'string' and lang ~= '' and lang or 'en_us'
end

M.spell_lang = spell_lang

local writing_window_options = {
  'number',
  'relativenumber',
  'signcolumn',
  'foldcolumn',
  'list',
  'wrap',
  'linebreak',
  'spell',
  'colorcolumn',
}

local writing_buffer_options = {
  'complete',
  'omnifunc',
  'spelllang',
}

local function restore_option(scope, win, name, value)
  if scope == 'win' then
    vim.wo[win][name] = value
  else
    vim.bo[win][name] = value
  end
end

--- Toggle distraction-free writing mode for the current window/buffer.
function M.toggle_writing_mode()
  local win = 0
  local bufnr = vim.api.nvim_get_current_buf()
  local saved = vim.w[win].writing_saved

  if vim.w[win].writing_mode then
    if saved then
      for name, value in pairs(saved.win) do restore_option('win', win, name, value) end
      for name, value in pairs(saved.buf) do restore_option('buf', bufnr, name, value) end
      if saved.completion == nil then
        pcall(vim.api.nvim_buf_del_var, bufnr, 'completion')
      else
        vim.b[bufnr].completion = saved.completion
      end
    end
    vim.w[win].writing_mode = false
    vim.w[win].writing_saved = nil
    notify('mode off')
    return
  end

  local saved_win, saved_buf = {}, {}
  for _, name in ipairs(writing_window_options) do saved_win[name] = vim.wo[win][name] end
  for _, name in ipairs(writing_buffer_options) do saved_buf[name] = vim.bo[bufnr][name] end
  vim.w[win].writing_saved = {
    win = saved_win,
    buf = saved_buf,
    completion = vim.b[bufnr].completion,
  }
  vim.w[win].writing_mode = true

  -- Disable all completion paths: blink.cmp (buffer-local switch), built-in
  -- keyword/buffer/omni completion sources, and LSP omnifunc.
  vim.b[bufnr].completion = false
  vim.bo[bufnr].complete = ''
  vim.bo[bufnr].omnifunc = ''

  vim.wo[win].number = false
  vim.wo[win].relativenumber = false
  vim.wo[win].signcolumn = 'no'
  vim.wo[win].foldcolumn = '0'
  vim.wo[win].list = false
  vim.wo[win].wrap = true
  vim.wo[win].linebreak = true
  vim.wo[win].colorcolumn = ''
  vim.wo[win].spell = true
  vim.bo[bufnr].spelllang = spell_lang()

  notify('mode on (wrapped, spell check on, completion off)')
end

--- Toggle spell checking in the current window.
function M.toggle_spell()
  local enabled = not vim.wo[0].spell
  vim.wo[0].spell = enabled
  if enabled then vim.bo[0].spelllang = spell_lang() end
  notify(enabled and ('spell check on (' .. spell_lang() .. ')') or 'spell check off')
end

local function grammar_clients(bufnr)
  local clients = {}
  for _, client in ipairs(vim.lsp.get_clients({ bufnr = bufnr })) do
    if client.name == grammar_lsp then clients[#clients + 1] = client end
  end
  return clients
end

local function grammar_config(bufnr)
  local ok, cfg = pcall(function() return vim.lsp.config[grammar_lsp] end)
  if not ok or type(cfg) ~= 'table' then return nil end
  cfg = vim.deepcopy(cfg)
  cfg.name = cfg.name or grammar_lsp

  local cmd = cfg.cmd
  local exe = type(cmd) == 'table' and cmd[1] or (type(cmd) == 'string' and cmd) or 'harper-ls'
  if vim.fn.executable(exe) ~= 1 then return nil, exe end

  if not cfg.root_dir then
    local root = vim.fs.root(bufnr, cfg.root_markers or { '.git' })
    if not root or root == '' then
      local name = vim.api.nvim_buf_get_name(bufnr)
      root = name ~= '' and vim.fs.dirname(name) or vim.fn.getcwd()
    end
    cfg.root_dir = root
  end
  return cfg
end

--- Toggle Harper grammar checking for the current buffer.
function M.toggle_grammar()
  local bufnr = vim.api.nvim_get_current_buf()
  local clients = grammar_clients(bufnr)

  if #clients > 0 then
    for _, client in ipairs(clients) do
      vim.lsp.buf_detach_client(bufnr, client.id)
      if not next(client.attached_buffers) then client:stop() end
    end
    notify('grammar check off')
    return
  end

  local cfg, missing = grammar_config(bufnr)
  if not cfg then
    if missing then
      notify('harper-ls not found; install with `mise use -g harper-ls`', vim.log.levels.WARN)
    else
      notify('no harper_ls LSP config available', vim.log.levels.WARN)
    end
    return
  end

  local id = vim.lsp.start(cfg, { bufnr = bufnr })
  if not id then
    notify('could not start harper-ls', vim.log.levels.WARN)
  else
    notify('grammar check on')
  end
end

--- Add writing-local mappings to the current buffer.
function M.setup_buffer()
  local function map(lhs, fn, desc)
    vim.keymap.set('n', lhs, fn, { buffer = 0, desc = desc })
  end
  map('<LocalLeader>ww', M.toggle_writing_mode, 'Toggle distraction-free writing mode')
  map('<LocalLeader>ws', M.toggle_spell, 'Toggle spell check')
  map('<LocalLeader>wg', M.toggle_grammar, 'Toggle grammar check (Harper)')

  -- Keep spell language in sync when a filetype enables spell by default.
  if vim.wo[0].spell then vim.bo[0].spelllang = spell_lang() end
end

return M
