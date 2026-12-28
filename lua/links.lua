-- Frequently used web links (port of user-lisp/links.el).

local M = {}

local opts = {
  quick_links = nil,
  open_url = nil,
}

local function fail(fmt, ...)
  error(string.format(fmt, ...), 0)
end

local function guarded(fn)
  return function(...)
    local ok, err = pcall(fn, ...)
    if not ok then
      vim.notify(tostring(err), vim.log.levels.ERROR)
      return nil
    end
    return err
  end
end

local function get_minipick()
  return _G.MiniPick or require('mini.pick')
end

local function open_url(url)
  if not url or url == '' then return end
  if opts.open_url then
    return opts.open_url(url)
  end
  if vim.ui and vim.ui.open then
    local ok, err = pcall(vim.ui.open, url)
    if not ok then fail('%s', tostring(err)) end
    return
  end
  local opener = vim.fn.has('mac') == 1 and 'open' or 'xdg-open'
  if vim.fn.executable(opener) == 0 then
    fail('%s executable is not available', opener)
  end
  vim.fn.jobstart({ opener, url }, { detach = true })
end

local function project_root()
  local root = vim.fs.root(0, '.git')
  if not root then
    root = vim.fs.root(vim.fn.getcwd(), '.git')
  end
  if not root then
    fail('Current directory is not in a project')
  end
  return root
end

local function combined_output(result)
  local stdout = result.stdout or ''
  local stderr = result.stderr or ''
  return vim.trim(stdout .. stderr)
end

local function project_command_result(program, args)
  if vim.fn.executable(program) == 0 then
    fail('%s executable is not available', program)
  end
  local cmd = { program }
  vim.list_extend(cmd, args or {})
  local ok, result = pcall(vim.system, cmd, { cwd = project_root(), text = true })
  if not ok then
    fail('%s executable is not available', program)
  end
  local completed = result:wait()
  return completed.code, vim.trim(completed.stdout or ''), completed
end

local function project_command(program, args)
  local status, stdout, completed = project_command_result(program, args)
  if status == 0 then
    return stdout
  end
  local message = combined_output(completed)
  if message == '' then
    message = string.format('%s exited with code %d', program, status)
  end
  fail('%s', message)
end

local function repository_remote_to_url(remote)
  remote = vim.trim(remote):gsub('%.git$', '')
  local host, path = remote:match('^https?://([^/]+)/(.+)$')
  if not host then
    host, path = remote:match('^git://([^/]+)/(.+)$')
  end
  if not host then
    host, path = remote:match('^ssh://[^@/:]*@?([^/:]+)[:/](.+)$')
  end
  if not host then
    host, path = remote:match('^[^@/:]+@([^/:]+)[:/](.+)$')
  end
  if not host then
    host, path = remote:match('^([^/:]+)[:/](.+)$')
  end
  if not host then
    fail('Cannot derive a browser URL from remote: %s', remote)
  end
  return string.format('https://%s/%s', host, path)
end

local function project_origin_url()
  return repository_remote_to_url(project_command('git', { 'remote', 'get-url', 'origin' }))
end

local function decode_json(text)
  local ok, decoded = pcall(vim.json.decode, text, { luanil = { object = true, array = true } })
  if not ok then error(decoded, 0) end
  return decoded
end

local function nonempty_list(value)
  return type(value) == 'table' and #value > 0
end

local function github_pull_request_candidates()
  local output = project_command('gh', {
    'pr', 'list', '--limit', '100',
    '--json', 'number,title,url,headRefName',
  })
  local ok, pull_requests = pcall(decode_json, output)
  if not ok then
    fail('Cannot parse GitHub pull requests: %s', tostring(pull_requests))
  end
  if not nonempty_list(pull_requests) then
    fail('No open pull requests in this repository')
  end
  local candidates = {}
  for _, pull_request in ipairs(pull_requests) do
    local number = pull_request['number']
    local title = pull_request['title']
    local branch = pull_request['headRefName']
    local url = pull_request['url']
    local text = string.format('#%s %s (%s)', tostring(number), tostring(title), tostring(branch))
    candidates[#candidates + 1] = {
      text = text,
      number = number,
      title = title,
      branch = branch,
      url = url,
    }
  end
  return candidates
end

local function make_link_picker(candidates, prompt, preview_lines, on_choose)
  local MiniPick = get_minipick()
  MiniPick.start({
    source = {
      name = prompt,
      items = candidates,
      preview = function(buf_id, item)
        if not vim.api.nvim_buf_is_valid(buf_id) then return end
        vim.api.nvim_buf_set_lines(buf_id, 0, -1, false, preview_lines(item))
      end,
      choose = function(item)
        vim.schedule(function() on_choose(item) end)
        return false
      end,
    },
  })
end

local function quick_links_list()
  local links = opts.quick_links
  if not links then return {} end
  -- Accept either an alist-like array of { description, url } pairs or a map.
  if vim.islist(links) then
    local result = {}
    for _, entry in ipairs(links) do
      if type(entry) == 'table' and entry[1] and entry[2] then
        result[#result + 1] = { description = tostring(entry[1]), url = tostring(entry[2]) }
      elseif type(entry) == 'table' and (entry.description or entry.url) then
        result[#result + 1] = { description = tostring(entry.description), url = tostring(entry.url) }
      end
    end
    return result
  end
  local descriptions = {}
  for description in pairs(links) do descriptions[#descriptions + 1] = description end
  table.sort(descriptions)
  local result = {}
  for _, description in ipairs(descriptions) do
    result[#result + 1] = { description = tostring(description), url = tostring(links[description]) }
  end
  return result
end

local function bookmarks_impl()
  local entries = quick_links_list()
  if #entries == 0 then
    fail('No quick links configured (set Config.quick_links)')
  end
  local candidates = {}
  for _, entry in ipairs(entries) do
    candidates[#candidates + 1] = {
      text = entry.description,
      url = entry.url,
    }
  end
  make_link_picker(candidates, 'Web bookmark', function(item)
    return { item.text, '', item.url }
  end, function(item)
    open_url(item.url)
  end)
end

local function project_pull_requests_impl()
  local candidates = github_pull_request_candidates()
  make_link_picker(candidates, 'Pull request', function(item)
    return {
      item.text,
      '',
      'Branch: ' .. tostring(item.branch),
      'URL:    ' .. tostring(item.url),
    }
  end, function(item)
    open_url(item.url)
  end)
end

local function project_repository_impl()
  open_url(project_origin_url())
end

local function current_branch_pull_request_impl()
  local status, stdout = project_command_result('gh', {
    'pr', 'view', '--json', 'url', '--jq', '.url',
  })
  if status == 0 then
    open_url(vim.trim(stdout))
  else
    project_command('gh', { 'pr', 'create', '--web' })
  end
end

local function current_branch()
  local branch = project_command('git', { 'branch', '--show-current' })
  if branch == '' then
    fail('Current directory is not on a branch')
  end
  return branch
end

local function current_branch_pull_request()
  local branch = current_branch()
  local output = project_command('gh', {
    'pr', 'list', '--head', branch, '--state', 'all', '--limit', '1',
    '--json', 'number,title,state,headRefName,reviewDecision,url',
  })
  local ok, parsed = pcall(decode_json, output)
  if not ok then
    fail('Cannot parse GitHub pull request: %s', tostring(parsed))
  end
  if not nonempty_list(parsed) then return nil end
  return parsed[1]
end

local function pull_request_checks(number)
  local status, stdout = project_command_result('gh', {
    'pr', 'checks', tostring(number), '--json', 'name,bucket',
  })
  local ok, checks = pcall(decode_json, stdout)
  if not ok then return nil, true end
  if not nonempty_list(checks) then
    if status ~= 0 then return nil, true end
    return {}, false
  end
  return checks, false
end

local function pull_request_check_summary(checks, unavailable)
  if unavailable then return 'unavailable' end
  local buckets = {}
  for _, check in ipairs(checks or {}) do
    buckets[#buckets + 1] = check['bucket']
  end
  local function has(value)
    for _, bucket in ipairs(buckets) do
      if bucket == value then return true end
    end
    return false
  end
  if #buckets == 0 then return 'no checks' end
  if has('fail') then return 'failing' end
  if has('pending') then return 'pending' end
  if has('cancel') then return 'cancelled' end
  local all_pass = true
  for _, bucket in ipairs(buckets) do
    if bucket ~= 'pass' then all_pass = false break end
  end
  if all_pass then return 'passing' end
  if has('skipping') then return 'skipped' end
  return 'mixed'
end

local function display_pull_request_info(pull_request, checks, unavailable)
  local lines = {
    'Pull request status',
    '===================',
    '',
  }
  if pull_request then
    local state = pull_request['state']
    local review = pull_request['reviewDecision']
    local review_text
    if review == 'APPROVED' then
      review_text = 'approved'
    elseif review == 'CHANGES_REQUESTED' then
      review_text = 'changes requested'
    elseif review == 'REVIEW_REQUIRED' then
      review_text = 'review required'
    else
      review_text = 'not yet approved'
    end
    lines[#lines + 1] = string.format('#%s %s',
      tostring(pull_request['number'] or ''), tostring(pull_request['title'] or ''))
    lines[#lines + 1] = 'State:   ' .. ((state and tostring(state):lower()) or 'unknown')
    lines[#lines + 1] = 'Branch:  ' .. tostring(pull_request['headRefName'] or 'unknown')
    lines[#lines + 1] = 'Review:  ' .. review_text
    lines[#lines + 1] = 'Checks:  ' .. pull_request_check_summary(checks, unavailable)
    lines[#lines + 1] = 'URL:     ' .. tostring(pull_request['url'] or 'unavailable')
    lines[#lines + 1] = ''
    lines[#lines + 1] = 'Checks:'
    if unavailable then
      lines[#lines + 1] = '  Check details unavailable.'
    elseif not checks or #checks == 0 then
      lines[#lines + 1] = '  No checks reported.'
    else
      for _, check in ipairs(checks) do
        local bucket = check['bucket'] or 'unknown'
        lines[#lines + 1] = string.format('  %s: %s',
          tostring(bucket):upper(), tostring(check['name'] or 'Unnamed check'))
      end
    end
  else
    lines[#lines + 1] = 'No pull request found for the current branch.'
  end

  local buf = vim.fn.bufnr('*Current PR*')
  if buf == -1 or not vim.api.nvim_buf_is_valid(buf) then
    buf = vim.api.nvim_create_buf(false, false)
    pcall(vim.api.nvim_buf_set_name, buf, '*Current PR*')
    vim.bo[buf].buftype = 'nofile'
    vim.bo[buf].bufhidden = 'hide'
    vim.bo[buf].swapfile = false
    vim.bo[buf].undolevels = -1
    vim.bo[buf].filetype = 'links-pr-info'
    vim.keymap.set('n', 'q', function()
      local wins = vim.api.nvim_list_wins()
      if #wins > 1 then vim.cmd('close') else vim.cmd('enew') end
    end, { buffer = buf, nowait = true, silent = true, desc = 'Close PR info buffer' })
  end
  vim.bo[buf].modifiable = true
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].modified = false
  vim.bo[buf].modifiable = false

  local wins = vim.fn.win_findbuf(buf)
  local win = wins[1]
  if not win then
    vim.cmd('split')
    win = vim.api.nvim_get_current_win()
    vim.api.nvim_win_set_buf(win, buf)
  end
  vim.wo[win].wrap = true
  vim.api.nvim_set_current_win(win)
  vim.api.nvim_win_set_cursor(win, { 1, 0 })
end

local function current_branch_pull_request_info_impl()
  vim.notify('Gathering PR information...', vim.log.levels.INFO)
  vim.cmd('redraw')
  local pull_request = current_branch_pull_request()
  local checks, unavailable = {}, false
  if pull_request then
    checks, unavailable = pull_request_checks(pull_request['number'])
  end
  display_pull_request_info(pull_request, checks, unavailable)
end

function M.bookmarks() bookmarks_impl() end
function M.project_pull_requests() project_pull_requests_impl() end
function M.project_repository() project_repository_impl() end
function M.current_branch_pull_request() current_branch_pull_request_impl() end
function M.current_branch_pull_request_info() current_branch_pull_request_info_impl() end

local function register_command(name, fn, desc, force)
  pcall(vim.api.nvim_del_user_command, name)
  vim.api.nvim_create_user_command(name, fn, { desc = desc, force = force })
end

function M.setup(user_opts)
  opts = vim.tbl_deep_extend('force', opts, user_opts or {})

  M.bookmarks = guarded(bookmarks_impl)
  M.project_pull_requests = guarded(project_pull_requests_impl)
  M.project_repository = guarded(project_repository_impl)
  M.current_branch_pull_request = guarded(current_branch_pull_request_impl)
  M.current_branch_pull_request_info = guarded(current_branch_pull_request_info_impl)

  register_command('LinksBookmarks', function() M.bookmarks() end, 'Select and open a frequently used web bookmark')
  register_command('LinksProjectRepository', function() M.project_repository() end, 'Open the project origin repository in a browser')
  register_command('LinksProjectPullRequests', function() M.project_pull_requests() end, 'Select and open an open pull request for the project')
  register_command('LinksCurrentBranchPullRequest', function() M.current_branch_pull_request() end, 'Open the current branch PR or its GitHub creation page')
  register_command('LinksCurrentBranchPullRequestInfo', function() M.current_branch_pull_request_info() end, 'Show details and CI status for the current branch PR')
end

return M
