-- Emacs compilation-mode-like command runner.
--
-- Runs a shell command asynchronously, streams its output into a persistent
-- `*compilation*` buffer, remembers commands per directory, and parses output
-- into the quickfix list using Neovim's 'errorformat'.

local M = {}

local opts = {
  compile_cmds = {},
  test_cmds = {},
}

local state = {
  buf = nil,
  job = nil,
  run = nil,
  run_id = 0,
  running = false,
  -- Last command run for :Recompile (keeps its original cwd and errorformat).
  last = nil,
  -- Last command run for each kind, used as a prompt fallback in new projects.
  last_by_kind = {},
  -- Commands per kind and working directory, so Enter repeats the last command.
  history = { compile = {}, test = {} },
  -- Quickfix items from the current compilation, for jumping from output lines.
  qf_items = {},
}

local function log(msg, level)
  vim.notify(msg, level or vim.log.levels.INFO)
end

local function spec_for(kind, ft)
  local specs = kind == 'test' and opts.test_cmds or opts.compile_cmds
  local spec = specs[ft]
  if type(spec) == 'string' then return { cmd = spec } end
  return spec
end

local function get_buffer()
  if state.buf and vim.api.nvim_buf_is_valid(state.buf) then return state.buf end

  local buf = vim.api.nvim_create_buf(false, true)
  pcall(vim.api.nvim_buf_set_name, buf, '*compilation*')
  vim.bo[buf].buftype = 'nofile'
  vim.bo[buf].bufhidden = 'hide'
  vim.bo[buf].swapfile = false
  vim.bo[buf].undolevels = -1
  vim.bo[buf].filetype = 'compilation'
  vim.bo[buf].modifiable = false

  local function map(lhs, rhs, desc)
    vim.keymap.set('n', lhs, rhs, { buffer = buf, nowait = true, silent = true, desc = desc })
  end
  map('q', function() M.close() end, 'Close compilation window')
  map('r', function() M.recompile() end, 'Recompile')
  map('g', function() M.recompile() end, 'Rerun last command')
  map('k', function() M.kill() end, 'Kill compilation')
  map('<CR>', function() M.jump_at_cursor() end, 'Jump to error under cursor')

  state.buf = buf
  return buf
end

local function write_lines(buf, lines, append)
  if #lines == 0 then return end
  vim.bo[buf].modifiable = true
  if append then
    local first = vim.api.nvim_buf_get_lines(buf, 0, 1, false)[1]
    if vim.api.nvim_buf_line_count(buf) == 1 and first == '' then
      vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
    else
      vim.api.nvim_buf_set_lines(buf, -1, -1, false, lines)
    end
  else
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  end
  vim.bo[buf].modified = false
  vim.bo[buf].modifiable = false
end

local function clear_buffer(buf)
  vim.bo[buf].modifiable = true
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, {})
  vim.bo[buf].modified = false
  vim.bo[buf].modifiable = false
end

local function show_buffer(buf, focus)
  local wins = vim.fn.win_findbuf(buf)
  local win = wins[1]
  if not win then
    vim.cmd('botright split')
    win = vim.api.nvim_get_current_win()
    vim.api.nvim_win_set_buf(win, buf)
    local height = math.max(5, math.min(15, math.floor(vim.o.lines * 0.3)))
    vim.api.nvim_win_set_height(win, height)
  end
  vim.wo[win].number = false
  vim.wo[win].relativenumber = false
  vim.wo[win].wrap = true
  vim.wo[win].cursorline = false
  vim.wo[win].signcolumn = 'no'
  if focus then vim.api.nvim_set_current_win(win) end
  return win
end

local function clean_line(line)
  line = line:gsub('\27%[[0-?]*[ -/]*[@-~]', '') -- CSI escape sequences
  line = line:gsub('\27%][^\7]*\7', '') -- OSC escape sequences
  line = line:gsub('\r+$', '')
  line = line:gsub('^.*\r', '') -- keep the final segment of carriage-return progress
  return line
end

local function follow_windows(buf)
  local old_last = vim.api.nvim_buf_line_count(buf)
  local following = {}
  for _, win in ipairs(vim.fn.win_findbuf(buf)) do
    if vim.api.nvim_win_is_valid(win) then
      local row = vim.api.nvim_win_get_cursor(win)[1]
      following[#following + 1] = { win, row >= old_last - 1 }
    end
  end
  return following
end

local function update_following(buf, following)
  if #following == 0 then return end
  local new_last = vim.api.nvim_buf_line_count(buf)
  for _, item in ipairs(following) do
    local win, was_following = item[1], item[2]
    if was_following and vim.api.nvim_win_is_valid(win) then
      vim.api.nvim_win_set_cursor(win, { new_last, 0 })
      vim.api.nvim_win_call(win, function() vim.cmd('normal! zb') end)
    end
  end
end

local function append_output(run, lines)
  if #lines == 0 then return end
  for _, line in ipairs(lines) do
    run.output[#run.output + 1] = line
  end
  local buf = run.buf
  if not vim.api.nvim_buf_is_valid(buf) then
    buf = get_buffer()
    run.buf = buf
    show_buffer(buf, true)
  end
  local following = follow_windows(buf)
  write_lines(buf, lines, true)
  update_following(buf, following)
end

local function handle_data(run, key, data)
  if not data then return end
  local partial = run.partials[key] or ''

  if #data == 1 then
    run.partials[key] = partial .. data[1]
    return
  end

  local lines = {}
  lines[1] = clean_line(partial .. data[1])
  for i = 2, #data - 1 do
    lines[#lines + 1] = clean_line(data[i])
  end
  run.partials[key] = data[#data]
  append_output(run, lines)
end

local function flush_partials(run)
  local lines = {}
  for _, key in ipairs({ 'stdout', 'stderr' }) do
    local partial = run.partials[key]
    if partial and partial ~= '' then
      lines[#lines + 1] = clean_line(partial)
    end
    run.partials[key] = ''
  end
  append_output(run, lines)
end

local function parse_errors(run)
  local ok, parsed = pcall(vim.fn.getqflist, { lines = run.output, efm = run.efm })
  if not ok then
    log('Invalid errorformat: ' .. tostring(parsed), vim.log.levels.ERROR)
    return {}
  end

  local items = {}
  for _, item in ipairs(parsed.items or {}) do
    if item.valid == 1 then items[#items + 1] = item end
  end
  return items
end

local function stop_current(message)
  if not state.running then return end
  local job = state.job
  local run = state.run
  state.run_id = state.run_id + 1
  state.running = false
  state.job = nil
  state.run = nil
  if job then pcall(vim.fn.jobstop, job) end
  if run and vim.api.nvim_buf_is_valid(run.buf) then
    write_lines(run.buf, {
      string.format('Compilation %s at %s', message or 'cancelled', os.date('%Y-%m-%d %H:%M:%S')),
    }, true)
  end
end

local function finish(run, code, event)
  if state.run_id ~= run.id then return end
  flush_partials(run)
  state.running = false
  state.job = nil
  state.run = nil

  local finished_at = os.date('%Y-%m-%d %H:%M:%S')
  local status
  if event == 'signal' then
    status = string.format('Compilation killed (signal %d) at %s', code or 0, finished_at)
  elseif code == 0 then
    status = 'Compilation finished successfully at ' .. finished_at
  else
    status = string.format('Compilation exited with code %d at %s', code or 0, finished_at)
  end

  if vim.api.nvim_buf_is_valid(run.buf) then
    write_lines(run.buf, { status }, true)
  end

  local items = parse_errors(run)
  state.qf_items = items
  vim.fn.setqflist({}, ' ', {
    title = ':Compile ' .. run.cmd,
    items = items,
  })

  if #items > 0 then
    log(string.format('Compilation finished with %d error%s', #items, #items == 1 and '' or 's'), vim.log.levels.WARN)
  else
    log(status, code == 0 and vim.log.levels.INFO or vim.log.levels.WARN)
  end
end

local function start(kind, cmd, cwd, efm)
  cmd = vim.trim(cmd or '')
  if cmd == '' then return end
  cwd = cwd or vim.fn.getcwd()
  efm = efm or vim.o.errorformat

  if state.running then stop_current('cancelled') end

  state.run_id = state.run_id + 1
  local id = state.run_id
  local buf = get_buffer()
  clear_buffer(buf)

  write_lines(buf, {
    string.format('-*- mode: compilation; default-directory: "%s" -*-', cwd),
    string.format('Compilation started at %s', os.date('%Y-%m-%d %H:%M:%S')),
    '$ ' .. cmd,
  }, false)

  state.qf_items = {}
  vim.fn.setqflist({}, ' ', { title = ':Compile ' .. cmd, items = {} })

  local entry = { cmd = cmd, efm = efm }
  state.history[kind][cwd] = entry
  state.last_by_kind[kind] = entry
  state.last = { cmd = cmd, cwd = cwd, efm = efm, kind = kind }

  local run = {
    id = id,
    cmd = cmd,
    cwd = cwd,
    efm = efm,
    kind = kind,
    buf = buf,
    output = {},
    partials = { stdout = '', stderr = '' },
  }
  state.run = run
  state.running = true

  local job = vim.fn.jobstart(cmd, {
    cwd = cwd,
    stdout_buffered = false,
    stderr_buffered = false,
    on_stdout = function(_, data)
      if id ~= state.run_id then return end
      handle_data(run, 'stdout', data)
    end,
    on_stderr = function(_, data)
      if id ~= state.run_id then return end
      handle_data(run, 'stderr', data)
    end,
    on_exit = function(_, code, event)
      if id ~= state.run_id then return end
      finish(run, code, event)
    end,
  })

  if job <= 0 then
    state.running = false
    state.job = nil
    state.run = nil
    write_lines(buf, { 'Failed to start command: ' .. cmd }, true)
    log('Failed to start compilation: ' .. cmd, vim.log.levels.ERROR)
    return
  end

  run.job = job
  state.job = job

  show_buffer(buf, true)
  local last = vim.api.nvim_buf_line_count(buf)
  for _, win in ipairs(vim.fn.win_findbuf(buf)) do
    if vim.api.nvim_win_is_valid(win) then
      vim.api.nvim_win_set_cursor(win, { last, 0 })
      vim.api.nvim_win_call(win, function() vim.cmd('normal! zb') end)
    end
  end
end

local function prompt(kind)
  local ft = vim.bo.filetype
  local cwd = vim.fn.getcwd()
  local spec = spec_for(kind, ft)
  local default_entry = state.history[kind][cwd]
    or (spec and { cmd = spec.cmd, efm = spec.efm })
    or state.last_by_kind[kind]
    or { cmd = kind == 'test' and 'make test' or 'make -k' }

  local default = default_entry.cmd
  local prompt_text = kind == 'test' and 'Test command: ' or 'Compile command: '

  vim.ui.input({ prompt = prompt_text, default = default, completion = 'file' }, function(input)
    if input == nil then return end
    input = vim.trim(input)
    if input == '' then input = default end
    if input == '' then return end

    local efm
    if spec and spec.cmd == input and spec.efm then
      efm = spec.efm
    else
      efm = default_entry.efm or (spec and spec.efm) or vim.o.errorformat
    end
    start(kind, input, cwd, efm)
  end)
end

local function run_direct(kind, args, cwd)
  args = vim.trim(args or '')
  if args == '' then
    prompt(kind)
    return
  end
  local spec = spec_for(kind, vim.bo.filetype)
  local efm = (spec and spec.efm) or vim.o.errorformat
  start(kind, args, cwd or vim.fn.getcwd(), efm)
end

function M.compile(args, cwd)
  run_direct('compile', args, cwd)
end

function M.test(args, cwd)
  run_direct('test', args, cwd)
end

function M.recompile(edit)
  local last = state.last
  if not last then
    if edit then
      prompt('compile')
    else
      log('No previous compilation command', vim.log.levels.WARN)
    end
    return
  end

  if edit then
    local default = last.cmd
    local prompt_text = last.kind == 'test' and 'Test command: ' or 'Compile command: '
    vim.ui.input({ prompt = prompt_text, default = default, completion = 'file' }, function(input)
      if input == nil then return end
      input = vim.trim(input)
      if input == '' then input = default end
      if input == '' then return end
      start(last.kind, input, last.cwd, last.efm)
    end)
    return
  end

  start(last.kind, last.cmd, last.cwd, last.efm)
end

function M.kill()
  if not state.running then
    log('No compilation running', vim.log.levels.INFO)
    return
  end
  stop_current('cancelled')
end

function M.close()
  if not state.buf or not vim.api.nvim_buf_is_valid(state.buf) then return end
  local wins = vim.fn.win_findbuf(state.buf)
  if #wins == 0 then return end
  local current = vim.api.nvim_get_current_win()
  local target = vim.tbl_contains(wins, current) and current or wins[1]
  if #vim.api.nvim_list_wins() > 1 then
    vim.api.nvim_win_close(target, false)
  else
    vim.cmd('enew')
  end
end

function M.open()
  if not state.buf or not vim.api.nvim_buf_is_valid(state.buf) then
    log('No compilation output yet', vim.log.levels.INFO)
    return
  end
  local win = show_buffer(state.buf, true)
  local last = vim.api.nvim_buf_line_count(state.buf)
  vim.api.nvim_win_set_cursor(win, { last, 0 })
  vim.api.nvim_win_call(win, function() vim.cmd('normal! zb') end)
end

function M.toggle()
  if state.buf and vim.api.nvim_buf_is_valid(state.buf) and #vim.fn.win_findbuf(state.buf) > 0 then
    M.close()
  else
    M.open()
  end
end

function M.jump_at_cursor()
  local buf = state.buf
  if not buf or not vim.api.nvim_buf_is_valid(buf) then return end
  local row = vim.api.nvim_win_get_cursor(0)[1]
  local line = vim.api.nvim_buf_get_lines(buf, row - 1, row, false)[1] or ''
  local efm = (state.last and state.last.efm) or vim.o.errorformat

  local ok, parsed = pcall(vim.fn.getqflist, { lines = { line }, efm = efm })
  local probe = ok and (parsed.items or {})[1] or nil
  if not probe or probe.valid ~= 1 then return end

  -- Match against the parsed output from this run so relative paths are
  -- resolved against the directory the command actually ran in.
  local item
  for _, candidate in ipairs(state.qf_items) do
    if candidate.lnum == probe.lnum and candidate.col == probe.col and candidate.text == probe.text then
      item = candidate
      break
    end
  end
  if not item then return end

  local path = vim.api.nvim_buf_get_name(item.bufnr)
  if path == '' then return end

  local current = vim.api.nvim_get_current_win()
  local previous = vim.fn.win_getid(vim.fn.winnr('#'))
  if previous ~= 0 and previous ~= current and vim.api.nvim_win_is_valid(previous)
    and vim.api.nvim_win_get_buf(previous) ~= buf then
    vim.api.nvim_set_current_win(previous)
  end

  local ok_edit, err = pcall(vim.cmd, { cmd = 'edit', args = { vim.fn.fnameescape(path) } })
  if not ok_edit then
    log('Could not open ' .. path .. ': ' .. tostring(err), vim.log.levels.ERROR)
    return
  end
  local line_count = vim.api.nvim_buf_line_count(0)
  local row = math.max(1, math.min(item.lnum or 1, line_count))
  local line_text = vim.api.nvim_buf_get_lines(0, row - 1, row, false)[1] or ''
  local col = math.min(math.max((item.col or 1) - 1, 0), math.max(#line_text - 1, 0))
  vim.api.nvim_win_set_cursor(0, { row, col })
end

function M.is_running() return state.running end

function M.setup(user_opts)
  opts = vim.tbl_deep_extend('force', opts, user_opts or {})

  vim.api.nvim_create_user_command('Compile', function(cmd)
    M.compile(cmd.args)
  end, { nargs = '*', desc = 'Run a command asynchronously (Emacs compilation mode)' })

  vim.api.nvim_create_user_command('Test', function(cmd)
    M.test(cmd.args)
  end, { nargs = '*', desc = 'Run a test command asynchronously' })

  vim.api.nvim_create_user_command('Recompile', function(cmd)
    M.recompile(cmd.bang)
  end, { bang = true, desc = 'Repeat the last compilation command (bang to edit)' })

  vim.api.nvim_create_user_command('CompileKill', function()
    M.kill()
  end, { desc = 'Kill the running compilation' })

  vim.api.nvim_create_user_command('CompileOpen', function()
    M.open()
  end, { desc = 'Open the compilation buffer' })
end

return M
