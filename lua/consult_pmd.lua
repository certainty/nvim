-- Project metadata lookup (port of user-lisp/consult-pmd.el).
--
-- Fetches project metadata from the PMD HTTP API, caches entity catalogs,
-- presents candidates with MiniPick (with detail previews), and opens
-- read-only detail buffers with entity-specific actions.

local M = {}

local AMQP_CATALOG_URL = 'https://project-metadata.nwse.io/amqp_catalog.json'

local opts = {
  base_url = 'https://project-metadata.nwse.io',
  api_key = nil,
  auth_source_user = 'pmd-api-key',
  cache_duration = 300,
  code_path = '~/code/xing',
  code_temp_path = vim.fn.stdpath('cache') .. '/pmd',
  amqp_catalog_url = AMQP_CATALOG_URL,
  project_local_target_path_function = nil,
}
local TYPES = {
  project = 'pmd-project',
  team = 'pmd-team',
  service_group = 'pmd-service-group',
  people = 'pmd-people',
  amqp_namespace = 'pmd-amqp-namespace',
}

local entities_data = {} -- [type] = { data = entity_map, timestamp = os.time() }
local entity_catalog_data = {} -- [type] = full catalog object
local force_cache_refresh = false
local detail_buffers = {}
local pick_namespace = vim.api.nvim_create_namespace('pmd-pick')
local detail_namespace = vim.api.nvim_create_namespace('pmd-detail')
local preview_namespace = vim.api.nvim_create_namespace('pmd-preview')

local function fail(fmt, ...)
  error(string.format(fmt, ...), 0)
end

local function guarded(fn)
  return function(...)
    local ok, result = pcall(fn, ...)
    if not ok then
      local message = type(result) == 'table' and (result.message or vim.inspect(result)) or tostring(result)
      vim.notify(message, vim.log.levels.ERROR)
      return nil
    end
    return result
  end
end

local function get_minipick()
  return _G.MiniPick or require('mini.pick')
end

-- Basic data helpers ---------------------------------------------------------

local function value_to_string(value)
  if value == nil then return nil end
  if type(value) == 'string' then return value end
  if type(value) == 'boolean' then return value and 'true' or 'false' end
  if type(value) == 'number' then return tostring(value) end
  return tostring(value)
end

local function list_string(values)
  if type(values) ~= 'table' then return nil end
  local items = {}
  for _, value in ipairs(values) do
    local string = value_to_string(value)
    if string ~= nil then items[#items + 1] = string end
  end
  if #items == 0 then return nil end
  return table.concat(items, ', ')
end

local function present_p(value)
  if value == nil then return false end
  if type(value) == 'string' then return value ~= '' end
  return true
end

local function is_nonempty_list(value)
  if type(value) ~= 'table' then return false end
  local count = 0
  for key in pairs(value) do
    if type(key) ~= 'number' or key < 1 or key % 1 ~= 0 then return false end
    count = count + 1
  end
  return count > 0 and count == #value
end

local function is_object(value)
  if type(value) ~= 'table' then return false end
  for key in pairs(value) do
    if type(key) ~= 'string' then return false end
  end
  return true
end

local function dig(tbl, ...)
  local current = tbl
  for _, key in ipairs({ ... }) do
    if type(current) == 'table' and current[key] ~= nil then
      current = current[key]
    else
      current = nil
      break
    end
  end
  if current == nil then return nil end
  -- Emacs `pmd--dig' returns nil when the final value is a hash-table.
  if type(current) == 'table' and is_object(current) and not is_nonempty_list(current) then
    return nil
  end
  return current
end

local function deepcopy_table(value)
  if type(value) ~= 'table' then return value end
  local copy = {}
  for key, item in pairs(value) do
    copy[key] = deepcopy_table(item)
  end
  return copy
end

-- HTTP ------------------------------------------------------------------------

local function url_encode(value)
  return tostring(value):gsub('([^%w%-%._~])', function(char)
    return string.format('%%%02X', string.byte(char))
  end)
end

local function base_url()
  local url = opts.base_url
  if not url or url == '' then
    fail('No PMD base URL configured; set Config.pmd_base_url')
  end
  return (url:gsub('/+$', ''))
end

local function make_url(path, params)
  local url_params = {}
  for key, value in pairs(params or {}) do
    url_params[#url_params + 1] = { tostring(key), tostring(value) }
  end
  table.sort(url_params, function(a, b) return a[1] < b[1] end)
  local base = base_url()
  if #url_params == 0 then
    return string.format('%s/%s', base, path)
  end
  local query = {}
  for _, param in ipairs(url_params) do
    query[#query + 1] = url_encode(param[1]) .. '=' .. url_encode(param[2])
  end
  return string.format('%s/%s?%s', base, path, table.concat(query, '&'))
end

local function auth_source_host()
  local url = opts.base_url or ''
  local host = url:match('^%a[%w+.-]*://([^/:]+)')
  if not host then host = url:match('^([^/:]+)') end
  return host
end

local function tokenize_auth_line(line)
  local tokens = {}
  local i = 1
  while i <= #line do
    local char = line:sub(i, i)
    if char:match('%s') then
      i = i + 1
    elseif char == '"' then
      local finish = line:find('"', i + 1, true)
      if not finish then break end
      tokens[#tokens + 1] = line:sub(i + 1, finish - 1)
      i = finish + 1
    else
      local finish = i
      while finish <= #line and not line:sub(finish, finish):match('%s') do
        finish = finish + 1
      end
      tokens[#tokens + 1] = line:sub(i, finish - 1)
      i = finish
    end
  end
  return tokens
end

local function find_in_authinfo(content, wanted_host, wanted_user)
  for line in content:gmatch('[^\r\n]+') do
    line = vim.trim(line)
    if line ~= '' and not line:match('^#') then
      local tokens = tokenize_auth_line(line)
      local entry = {}
      for i = 1, #tokens - 1, 2 do
        local key, value = tokens[i], tokens[i + 1]
        entry[key] = value
        if key == 'machine' or key == 'host' then
          entry.machine = entry.machine or value
        end
      end
      local host = entry.machine or entry.host
      local user = entry.login or entry.user
      local secret = entry.password or entry.secret
      if host == wanted_host and user == wanted_user and secret then
        return secret
      end
    end
  end
  return nil
end

local function auth_source_secret()
  local host = auth_source_host()
  if not host then return nil end
  local user = opts.auth_source_user
  local home = vim.fn.expand('~')
  for _, name in ipairs({ '.authinfo', '.netrc' }) do
    local path = home .. '/' .. name
    if vim.fn.filereadable(path) == 1 then
      local content = table.concat(vim.fn.readfile(path), '\n')
      local secret = find_in_authinfo(content, host, user)
      if secret then return secret end
    end
  end
  local gpg_path = home .. '/.authinfo.gpg'
  if vim.fn.filereadable(gpg_path) == 1 and vim.fn.executable('gpg') == 1 then
    local result = vim.system({ 'gpg', '--batch', '--quiet', '--decrypt', gpg_path }, { text = true }):wait()
    if result.code == 0 and result.stdout then
      local secret = find_in_authinfo(result.stdout, host, user)
      if secret then return secret end
    end
  end
  local pass_path = home .. '/.password-store/' .. host .. '/' .. user .. '.gpg'
  if vim.fn.filereadable(pass_path) == 1 and vim.fn.executable('pass') == 1 then
    local result = vim.system({ 'pass', 'show', host .. '/' .. user }, { text = true }):wait()
    if result.code == 0 and result.stdout then
      return vim.trim(result.stdout)
    end
  end
  return nil
end

local function api_key()
  if opts.api_key ~= nil then return opts.api_key end
  local env_key = vim.env.PMD_API_KEY
  if env_key and env_key ~= '' then return env_key end
  local secret = auth_source_secret()
  if secret then return secret end
  fail('No PMD API key configured; set Config.pmd_api_key or add an auth-source entry for %s as user %s',
    auth_source_host() or opts.base_url or '', opts.auth_source_user)
end

local function decode_json(text)
  local ok, decoded = pcall(vim.json.decode, text, { luanil = { object = true, array = true } })
  if not ok then error(decoded, 0) end
  return decoded
end

local function curl_json(url, headers, label)
  if vim.fn.executable('curl') == 0 then
    fail('curl executable is not available')
  end
  local args = {
    'curl', '--disable', '--silent', '--show-error', '--location',
    '--max-time', '10', '--write-out', '\n%{http_code}',
  }
  for key, value in pairs(headers or {}) do
    vim.list_extend(args, { '--header', key .. ': ' .. value })
  end
  args[#args + 1] = url
  local result = vim.system(args, { text = true }):wait()
  local stdout = result.stdout or ''
  local body, status = stdout:match('^(.*)\n(%d%d%d)$')
  if not status then
    body = stdout
  end
  local code = status and tonumber(status) or nil
  if result.code ~= 0 then
    if code and code >= 400 then
      fail('%s request failed (HTTP %d)', label, code)
    end
    local message = vim.trim(result.stderr or '')
    if message == '' then message = vim.trim(stdout) end
    if message == '' then message = string.format('curl exited with code %d', result.code or -1) end
    fail('%s request failed: %s', label, message)
  end
  if not code or code < 200 or code > 299 then
    fail('%s request failed (HTTP %s)', label, status or 'unknown')
  end
  return decode_json(body)
end

local function api_request(path, params)
  local request_params = {}
  for key, value in pairs(params or {}) do request_params[key] = value end
  if request_params.format == nil then request_params.format = 'json' end
  local url = make_url(path, request_params)
  return curl_json(url, { ['X-PMD-API-KEY'] = tostring(api_key()) }, 'PMD')
end

local function json_request(url)
  return curl_json(url, nil, 'PMD catalog')
end

-- Cache -----------------------------------------------------------------------

local function cache_clear_type(type_)
  entities_data[type_] = nil
  entity_catalog_data[type_] = nil
end

local function maybe_invalidate_cache(type_)
  local record = entities_data[type_]
  if record and record.timestamp then
    local elapsed = os.time() - record.timestamp
    if elapsed > opts.cache_duration then
      cache_clear_type(type_)
    end
  end
end

local function fetch_cached_entities(type_, fetch_fn, ...)
  if force_cache_refresh then
    cache_clear_type(type_)
  else
    maybe_invalidate_cache(type_)
  end
  local record = entities_data[type_]
  if record then
    vim.notify('PMD Cache hit for type ' .. tostring(type_), vim.log.levels.INFO)
    return record.data
  end
  local data = fetch_fn(...)
  if data ~= nil then
    entities_data[type_] = { data = data, timestamp = os.time() }
  end
  return data
end

local function fetch_entities(type_, path)
  return fetch_cached_entities(type_, api_request, path)
end

local function json_catalog_entities(type_, url, collection, id_field)
  local catalog = json_request(url)
  local items = type(catalog) == 'table' and catalog[collection] or nil
  if type(items) ~= 'table' then
    fail('PMD catalog %s has no %s array', url, collection)
  end
  entity_catalog_data[type_] = catalog
  local entities = {}
  for _, item in ipairs(items) do
    if not is_object(item) then
      fail('PMD catalog %s contains a non-object in %s', url, collection)
    end
    local id = value_to_string(item[id_field])
    if present_p(id) then
      entities[id] = item
    end
  end
  return entities
end

local function fetch_json_catalog(type_, url, collection, id_field)
  return fetch_cached_entities(type_, json_catalog_entities, type_, url, collection, id_field)
end

local display_functions = {}

local function recover_entity(type_, id)
  local record = entities_data[type_]
  if not record then
    fail('[BUG] No data fetched for entity type %s', tostring(type_))
  end
  local entities = record.data
  local resolved_id = id
  if not (type(id) == 'string' and entities[id]) then
    local resolved = nil
    local display_fn = display_functions[type_]
    if display_fn then
      for candidate_id, data in pairs(entities) do
        if display_fn(data) == id then
          resolved = candidate_id
          break
        end
      end
    end
    if not resolved then
      fail('[BUG] No data for entity with given id')
    end
    resolved_id = resolved
  end
  local data = entities[resolved_id]
  if type(data) ~= 'table' then
    fail('[BUG] No data for entity with given id')
  end
  return data, resolved_id
end

-- Display helpers -------------------------------------------------------------

local function property_label(key)
  key = tostring(key):gsub('[-_]', ' ')
  local words = {}
  for word in key:gmatch('%S+') do
    words[#words + 1] = word:sub(1, 1):upper() .. word:sub(2):lower()
  end
  return table.concat(words, ' ')
end

local function icon_with_label(label, caption)
  return string.format('%s %s', label, value_to_string(caption) or '')
end

local function icon_github(caption) return icon_with_label('gh:', caption) end
local function icon_team(caption) return icon_with_label('team:', caption) end
local function icon_mail(caption) return icon_with_label('mail:', caption) end
local function icon_tags(caption) return icon_with_label('tags:', caption) end

local function pad(value, width)
  local text = value_to_string(value) or ''
  local display_width = vim.fn.strdisplaywidth(text)
  if display_width <= width then
    return text .. string.rep(' ', width - display_width)
  end
  if width <= 1 then return text:sub(1, width) end
  local result = ''
  local used = 0
  local target = width - 1
  for _, char_code in ipairs(vim.fn.str2list(text)) do
    local char = vim.fn.nr2char(char_code)
    local char_width = vim.fn.strdisplaywidth(char)
    if used + char_width > target then break end
    result = result .. char
    used = used + char_width
  end
  local ellipsis = '…'
  if used + vim.fn.strdisplaywidth(ellipsis) <= width then
    result = result .. ellipsis
    used = used + vim.fn.strdisplaywidth(ellipsis)
  end
  if used < width then result = result .. string.rep(' ', width - used) end
  return result
end

local function annotate_columns(candidate, columns)
  local line = candidate.text
  local spans = {}
  for _, column in ipairs(columns) do
    local value, width, highlight = column[1], column[2], column[3]
    if present_p(value) then
      line = line .. '  '
      local padded = pad(value, width)
      local start_col = #line
      line = line .. padded
      spans[#spans + 1] = { col = start_col, end_col = #line, hl = highlight }
    end
  end
  candidate.display = line
  candidate.spans = spans
end

local function apply_highlights(buf, namespace, highlights)
  vim.api.nvim_buf_clear_namespace(buf, namespace, 0, -1)
  for _, highlight in ipairs(highlights or {}) do
    pcall(vim.api.nvim_buf_set_extmark, buf, namespace, highlight.line, highlight.col, {
      end_row = highlight.end_line or highlight.line,
      end_col = highlight.end_col,
      hl_group = highlight.hl,
      priority = 150,
    })
  end
end

-- Entity display functions ----------------------------------------------------

display_functions[TYPES.project] = function(data)
  local name = value_to_string(data.name)
  local id = value_to_string(data.id)
  if present_p(name) then return name end
  return id
end

display_functions[TYPES.team] = function(data)
  local name = value_to_string(data.name)
  local id = value_to_string(data.id)
  if present_p(name) then return name end
  return id
end

display_functions[TYPES.service_group] = function(data)
  local name = value_to_string(data.name)
  local id = value_to_string(data.id)
  if present_p(name) then return name end
  return id
end

display_functions[TYPES.people] = function(data)
  local name = value_to_string(data.display_name)
  local id = value_to_string(data.id)
  if present_p(name) then return name end
  return id
end

display_functions[TYPES.amqp_namespace] = function(data)
  return value_to_string(data.namespace)
end

local function completion_candidate(display, type_, id, data)
  return {
    text = display,
    type = type_,
    id = id,
    data = data,
  }
end

-- Annotators ------------------------------------------------------------------

local function project_columns(data)
  local contacts = list_string(dig(data, 'people', 'contact'))
  local head = value_to_string(dig(data, 'people', 'head'))
  return {
    { icon_team(data.team), 20, 'Identifier' },
    { value_to_string(data.service_type), 20, 'Type' },
    { value_to_string(data.org_unit), 12, 'Identifier' },
    { value_to_string(data.product_lifecycle), 22, 'Comment' },
    { head, 20, 'DiagnosticOk' },
    { contacts, 60, 'Comment' },
    { icon_tags(list_string(data.tags)), 24, 'Constant' },
  }
end

local function team_columns(data)
  return {
    { value_to_string(data.head), 24, 'String' },
    { value_to_string(data.email), 32, 'Type' },
    { value_to_string(data.cost_centre), 12, 'Constant' },
    { list_string(data.contacts), 40, 'Comment' },
  }
end

local function service_group_columns(data)
  return {
    { 'heads: ' .. (list_string(data.heads) or ''), 52, 'String' },
    { 'directors: ' .. (list_string(data.directors) or ''), 52, 'DiagnosticOk' },
    { value_to_string(data.description), 80, 'Comment' },
  }
end

local function people_columns(data)
  return {
    { icon_mail(data.email), 40, 'String' },
    { icon_github(data.github_com), 28, 'String' },
  }
end

local function amqp_columns(data)
  return {
    { 'messages: ' .. (value_to_string(data.message_count) or '—'), 24, 'Constant' },
  }
end

-- Candidate builders ----------------------------------------------------------

local function entity_candidates(type_, entities, annotator)
  if type(entities) ~= 'table' then
    fail('PMD response for %s is not an object', tostring(type_))
  end
  local candidates = {}
  for id, data in pairs(entities) do
    local display = display_functions[type_](data) or value_to_string(id) or tostring(id)
    local candidate = completion_candidate(display, type_, id, data)
    annotate_columns(candidate, annotator(data))
    candidates[#candidates + 1] = candidate
  end
  table.sort(candidates, function(left, right) return left.text < right.text end)
  return candidates
end

local function projects_candidates()
  local projects = fetch_entities(TYPES.project, 'projects')
  return entity_candidates(TYPES.project, projects, project_columns)
end

local function teams_candidates()
  vim.notify('Fetching team metadata...', vim.log.levels.INFO)
  local teams = fetch_entities(TYPES.team, 'teams')
  return entity_candidates(TYPES.team, teams, team_columns)
end

local function servicegroups_candidates()
  vim.notify('Fetching servicegroups metadata...', vim.log.levels.INFO)
  local servicegroups = fetch_entities(TYPES.service_group, 'service_groups')
  return entity_candidates(TYPES.service_group, servicegroups, service_group_columns)
end

local function people_candidates()
  vim.notify('Fetching people metadata...', vim.log.levels.INFO)
  local people = fetch_entities(TYPES.people, 'emails')
  return entity_candidates(TYPES.people, people, people_columns)
end

local function catalog_candidates(type_, url, collection, id_field, display_field, annotator)
  local entities = fetch_json_catalog(type_, url, collection, id_field)
  local candidates = {}
  for id, data in pairs(entities) do
    local display = value_to_string(data[display_field]) or id
    local candidate = completion_candidate(display, type_, id, data)
    annotate_columns(candidate, annotator(data))
    candidates[#candidates + 1] = candidate
  end
  table.sort(candidates, function(left, right) return left.text < right.text end)
  return candidates
end

local function amqp_candidates()
  vim.notify('Fetching AMQP catalog...', vim.log.levels.INFO)
  return catalog_candidates(
    TYPES.amqp_namespace, opts.amqp_catalog_url,
    'namespaces', 'namespace', 'namespace', amqp_columns
  )
end

-- Actions ---------------------------------------------------------------------

local function open_url(url)
  if not url or url == '' then return end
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

local function copy_to_clipboard(text, message)
  if not text then return end
  vim.fn.setreg('+', text)
  vim.notify(message or ('Copied: ' .. text), vim.log.levels.INFO)
end

local function projects_repository_url(project_id)
  local data = recover_entity(TYPES.project, project_id)
  local server_url = value_to_string(dig(data, 'git', 'server_url'))
  local account = value_to_string(dig(data, 'git', 'account'))
  local repo = value_to_string(dig(data, 'git', 'repo'))
  return string.format('%s/%s/%s', tostring(server_url), tostring(account), tostring(repo))
end

local function projects_repository_slug(project_id)
  local data = recover_entity(TYPES.project, project_id)
  local account = value_to_string(dig(data, 'git', 'account'))
  local repo = value_to_string(dig(data, 'git', 'repo'))
  return string.format('%s/%s', tostring(account), tostring(repo))
end

local function projects_path_component(value)
  local component = value_to_string(value)
  if not component then return nil end
  component = vim.trim(component)
  if component == '' or component == '.' or component == '..' or component:find('[/\\]') then
    return nil
  end
  return component
end

local function projects_default_local_target_path(project, base_path)
  local team = tostring(value_to_string(project.team) or ''):lower()
  local org_dir = team == 'backend-foundations' and 'backend-foundations' or 'others'
  local service_group = projects_path_component(project.service_group)
  local service_type = value_to_string(project.service_type)
  local type_map = {
    documentation = 'docs',
    infrastructure = 'infra',
    library = 'libraries',
    ['mono-repo'] = 'service-groups',
    service = 'services',
    ['third-party'] = 'third-party',
    tool = 'tools',
  }
  local type_dir = service_type and type_map[service_type] or nil
  local category = service_group or type_dir
  local repo = projects_path_component(dig(project, 'git', 'repo'))
  if not (category and repo) then
    fail('PMD project lacks a usable service group or service type, or git.repo')
  end
  local base = vim.fn.expand(base_path)
  return vim.fn.fnamemodify(base .. '/' .. table.concat({ org_dir, category, repo }, '/'), ':p')
end

local function projects_preferred_clone_url(repo_url)
  if repo_url:sub(1, 8) == 'https://' then
    local host, path = repo_url:match('^https://([^/]+)/(.+)$')
    if host and path then
      path = path:gsub('^/+', ''):gsub('/+$', '')
      return string.format('git@%s:%s', host, path)
    end
  end
  return repo_url
end

local function current_buffer_item(expected_type)
  local buf = vim.api.nvim_get_current_buf()
  if vim.b[buf].pmd_item_type == expected_type and vim.b[buf].pmd_item_id then
    return vim.b[buf].pmd_item_id
  end
  return nil
end

local function action_item_id(expected_type, id)
  id = id or current_buffer_item(expected_type)
  if not id then
    fail('This action does not apply to the displayed PMD item')
  end
  return id
end

local function projects_clone_repository(project_id, base_path)
  if not (type(base_path) == 'string' and base_path ~= '') then
    fail('Clone base path is not configured')
  end
  local data = recover_entity(TYPES.project, project_id)
  local repo_url = projects_repository_url(project_id)
  local target_fn = opts.project_local_target_path_function or projects_default_local_target_path
  local target_dir = target_fn(data, base_path)
  local repo_slug = projects_repository_slug(project_id)
  local clone_url = projects_preferred_clone_url(repo_url)
  if not (type(target_dir) == 'string' and target_dir ~= '') then
    fail('PMD local target path function returned no path')
  end
  if vim.fn.executable('git') == 0 then
    fail('git executable is not available')
  end
  if vim.fn.isdirectory(target_dir) == 1 then
    vim.notify('Repository already exists: ' .. target_dir, vim.log.levels.INFO)
    return
  end
  local parent = vim.fn.fnamemodify(target_dir, ':h')
  vim.fn.mkdir(parent, 'p')
  local result = vim.system({ 'git', 'clone', clone_url, target_dir }, { text = true }):wait()
  local clone_buf = vim.fn.bufnr('*pmd-git-clone*')
  if clone_buf == -1 or not vim.api.nvim_buf_is_valid(clone_buf) then
    clone_buf = vim.api.nvim_create_buf(false, false)
    pcall(vim.api.nvim_buf_set_name, clone_buf, '*pmd-git-clone*')
    vim.bo[clone_buf].buftype = 'nofile'
    vim.bo[clone_buf].bufhidden = 'hide'
    vim.bo[clone_buf].swapfile = false
  end
  vim.bo[clone_buf].modifiable = true
  vim.api.nvim_buf_set_lines(clone_buf, 0, -1, false,
    vim.split((result.stdout or '') .. (result.stderr or ''), '\n', { plain = true }))
  vim.bo[clone_buf].modified = false
  vim.bo[clone_buf].modifiable = false
  if result.code == 0 then
    vim.notify(string.format('Cloned %s to %s', repo_slug, target_dir), vim.log.levels.INFO)
  else
    fail('git clone failed for %s (see *pmd-git-clone*)', repo_slug)
  end
end

local function projects_open_repository(id)
  id = action_item_id(TYPES.project, id)
  open_url(projects_repository_url(id))
end

local function projects_copy_repo_url(id)
  id = action_item_id(TYPES.project, id)
  local url = projects_repository_url(id)
  copy_to_clipboard(url, 'Copied repository URL: ' .. tostring(url))
end

local function projects_copy_repo_slug(id)
  id = action_item_id(TYPES.project, id)
  local slug = projects_repository_slug(id)
  copy_to_clipboard(slug, 'Copied repository slug: ' .. tostring(slug))
end

local function projects_open_teams_channel(id)
  id = action_item_id(TYPES.project, id)
  local data = recover_entity(TYPES.project, id)
  local url = dig(data, 'msteams', 'channel_url')
  if url then open_url(url) end
end

local function projects_open_teams_alerting_channel(id)
  id = action_item_id(TYPES.project, id)
  local data = recover_entity(TYPES.project, id)
  local url = dig(data, 'alerting', 'msteams_channel_url')
  if url then open_url(url) end
end

local function projects_open_documentation(id)
  id = action_item_id(TYPES.project, id)
  local data = recover_entity(TYPES.project, id)
  local doc_url = dig(data, 'documentation')
  if doc_url then
    open_url(doc_url)
  else
    vim.notify('No documentation URL found for project ' .. tostring(id), vim.log.levels.WARN)
  end
end

local function projects_clone_permanent(id)
  id = action_item_id(TYPES.project, id)
  projects_clone_repository(id, vim.fn.expand(opts.code_path))
end

local function projects_clone_temporary(id)
  id = action_item_id(TYPES.project, id)
  projects_clone_repository(id, vim.fn.expand(opts.code_temp_path))
end

local function projects_search_github(id)
  id = action_item_id(TYPES.project, id)
  local slug = projects_repository_slug(id)
  vim.ui.input({ prompt = 'GitHub code search in ' .. tostring(slug) .. ': ' }, function(query)
    if not query or vim.trim(query) == '' then return end
    local url = string.format('https://github.com/search?q=%s&type=code',
      url_encode('repo:' .. slug .. ' ' .. vim.trim(query)))
    local ok, err = pcall(open_url, url)
    if not ok then vim.notify(tostring(err), vim.log.levels.ERROR) end
  end)
end

local function projects_browse_github(id)
  id = action_item_id(TYPES.project, id)
  local slug = projects_repository_slug(id)
  open_url('https://github.com/' .. tostring(slug))
end

local function team_channel_url(team_id)
  local data = recover_entity(TYPES.team, team_id)
  return dig(data, 'msteams', 'channel_url')
end

local function teams_open_channel(id)
  id = action_item_id(TYPES.team, id)
  local url = team_channel_url(id)
  if url then open_url(url) end
end

local function teams_copy_channel_url(id)
  id = action_item_id(TYPES.team, id)
  local url = team_channel_url(id)
  if url then copy_to_clipboard(url, 'Copied team channel URL to clipboard.') end
end

local function teams_open_alerting_channel(id)
  id = action_item_id(TYPES.team, id)
  local data = recover_entity(TYPES.team, id)
  local url = value_to_string(dig(data, 'alerting', 'msteams_channel_url'))
  if url then open_url(url) end
end

local function teams_copy_alerting_channel(id)
  id = action_item_id(TYPES.team, id)
  local data = recover_entity(TYPES.team, id)
  local url = value_to_string(dig(data, 'alerting', 'msteams_channel_url'))
  if url then copy_to_clipboard(url, 'Copied team alerting channel URL to clipboard.') end
end

local function teams_copy_email(id)
  id = action_item_id(TYPES.team, id)
  local data = recover_entity(TYPES.team, id)
  local email = value_to_string(data.email)
  if email then copy_to_clipboard(email, 'Copied email: ' .. email) end
end

local function teams_open_confluence(id)
  id = action_item_id(TYPES.team, id)
  local data = recover_entity(TYPES.team, id)
  local confluence_key = value_to_string(dig(data, 'confluence', 'key'))
  if confluence_key then
    open_url('https://new-work.atlassian.net/wiki/spaces/' .. confluence_key)
  end
end

local function people_copy_email(id)
  id = action_item_id(TYPES.people, id)
  local data = recover_entity(TYPES.people, id)
  local email = value_to_string(data.email)
  if email then copy_to_clipboard(email, 'Copied email: ' .. email) end
end

local action_maps = {
  [TYPES.project] = {
    { 'r', 'Open Repository', function(id) projects_open_repository(id) end },
    { 'R', 'Copy Repo Url', function(id) projects_copy_repo_url(id) end },
    { 's', 'Copy Repo Slug', function(id) projects_copy_repo_slug(id) end },
    { 't', 'Open Teams Channel', function(id) projects_open_teams_channel(id) end },
    { 'a', 'Open Teams Alerting Channel', function(id) projects_open_teams_alerting_channel(id) end },
    { 'd', 'Open Project Documentation', function(id) projects_open_documentation(id) end },
    { 'c', 'Clone Repository Permanent', function(id) projects_clone_permanent(id) end },
    { 'C', 'Clone Repository Temporary', function(id) projects_clone_temporary(id) end },
    { 'g', 'Search Github Repo', function(id) projects_search_github(id) end },
    { 'e', 'Browse Github Repo', function(id) projects_browse_github(id) end },
  },
  [TYPES.team] = {
    { 't', 'Open Team Channel', function(id) teams_open_channel(id) end },
    { 'T', 'Copy Team Channel Url', function(id) teams_copy_channel_url(id) end },
    { 'e', 'Copy Team Email', function(id) teams_copy_email(id) end },
    { 'c', 'Open Team Confluence', function(id) teams_open_confluence(id) end },
    { 'a', 'Open Team Alerting Channel', function(id) teams_open_alerting_channel(id) end },
    { 'A', 'Copy Team Alerting Channel', function(id) teams_copy_alerting_channel(id) end },
  },
  [TYPES.people] = {
    { 'e', 'Copy Person Email', function(id) people_copy_email(id) end },
  },
}

-- Detail rendering ------------------------------------------------------------

local property_groups = {
  { id = 'overview', title = 'Overview' },
  { id = 'catalog', title = 'Catalog' },
  { id = 'ownership', title = 'Ownership' },
  { id = 'technology', title = 'Technology' },
  { id = 'service-context', title = 'Service context' },
  { id = 'links', title = 'Links and channels' },
  { id = 'other', title = 'Other properties' },
}

local function property_group(key)
  local name = tostring(key):lower()
  local function member(list)
    for _, item in ipairs(list) do
      if name == item then return true end
    end
    return false
  end
  if name == 'description' then return 'overview' end
  if member({ 'audit', 'collected_at', 'diagnostics', 'environment', 'namespace_count', 'stale' }) then
    return 'catalog'
  end
  if member({
    'team', 'org_unit', 'people', 'head', 'heads', 'director', 'directors',
    'contacts', 'contact', 'owner', 'owners', 'email', 'cost_centre',
  }) or name:match('lead') or name:match('owner') or name:match('contact') then
    return 'ownership'
  end
  if member({
    'technology', 'technologies', 'technology_stack', 'service_type', 'tags',
  }) or name:match('technolog') or name:match('language') or name:match('framework')
    or name:match('runtime') or name:match('platform') or name:match('tag') then
    return 'technology'
  end
  if member({
    'service_group', 'product_lifecycle', 'lifecycle', 'status', 'maturity',
    'tier', 'namespace', 'message_count',
  }) or name:match('lifecycle') or name:match('service_group') then
    return 'service-context'
  end
  if member({
    'git', 'msteams', 'alerting', 'confluence', 'documentation', 'github_com', 'website',
  }) or name:match('url$') or name:match('uri$') or name:match('link$') then
    return 'links'
  end
  return 'other'
end

local function new_renderer()
  local renderer = { chunks = {}, line = 0, col = 0, highlights = {} }
  function renderer.add(text)
    if text == nil then return end
    text = tostring(text)
    renderer.chunks[#renderer.chunks + 1] = text
    local _, newlines = text:gsub('\n', '')
    if newlines > 0 then
      renderer.line = renderer.line + newlines
      renderer.col = #(text:match('([^\n]*)$') or '')
    else
      renderer.col = renderer.col + #text
    end
  end
  function renderer.add_highlighted(text, hl)
    if text == nil then return end
    local start_line, start_col = renderer.line, renderer.col
    renderer.add(text)
    renderer.highlights[#renderer.highlights + 1] = {
      line = start_line,
      col = start_col,
      end_line = renderer.line,
      end_col = renderer.col,
      hl = hl,
    }
  end
  function renderer.finish()
    local text = table.concat(renderer.chunks)
    local lines = vim.split(text, '\n', { plain = true })
    if lines[#lines] == '' then table.remove(lines) end
    if #lines == 0 then lines = { '' } end
    return lines, renderer.highlights
  end
  return renderer
end

local insert_property

local function insert_property_value(renderer, value, depth)
  local indent = string.rep('  ', depth)
  if type(value) == 'table' then
    if is_nonempty_list(value) then
      for _, item in ipairs(value) do
        renderer.add(indent)
        renderer.add('• ')
        if type(item) == 'table' then
          renderer.add('\n')
          insert_property_value(renderer, item, depth + 1)
        else
          local text = (value_to_string(item) or '—'):gsub('\n', '\n' .. indent .. '  ')
          renderer.add(text .. '\n')
        end
      end
    else
      local keys = {}
      for key in pairs(value) do keys[#keys + 1] = key end
      table.sort(keys, function(left, right) return tostring(left) < tostring(right) end)
      if #keys == 0 then
        renderer.add('—\n')
      else
        for _, key in ipairs(keys) do
          insert_property(renderer, tostring(key), value[key], depth)
        end
      end
    end
  elseif value == nil then
    renderer.add('—\n')
  else
    local text = (value_to_string(value) or '—'):gsub('\n', '\n' .. indent)
    renderer.add(text .. '\n')
  end
end

insert_property = function(renderer, key, value, depth)
  local indent = string.rep('  ', depth)
  renderer.add(indent)
  renderer.add_highlighted(property_label(key), 'Keyword')
  renderer.add(': ')
  if type(value) == 'table' then
    if next(value) == nil then
      renderer.add('—\n')
    else
      renderer.add('\n')
      insert_property_value(renderer, value, depth + 1)
    end
  else
    insert_property_value(renderer, value, depth)
  end
end

local function insert_grouped_properties(renderer, data)
  local properties = {}
  for key, value in pairs(data) do
    if key ~= 'name' and key ~= 'display_name' and key ~= 'id' then
      properties[#properties + 1] = { key = key, value = value }
    end
  end
  for _, group in ipairs(property_groups) do
    local items = {}
    for _, property in ipairs(properties) do
      if property_group(property.key) == group.id then
        items[#items + 1] = property
      end
    end
    table.sort(items, function(left, right)
      return tostring(left.key) < tostring(right.key)
    end)
    if #items > 0 then
      renderer.add_highlighted(group.title, 'Statement')
      renderer.add('\n')
      for _, property in ipairs(items) do
        insert_property(renderer, tostring(property.key), property.value, 1)
      end
      renderer.add('\n')
    end
  end
end

local function insert_binding_legend(renderer, type_)
  local bindings = { { 'q', 'Close detail buffer' } }
  for _, action in ipairs(action_maps[type_] or {}) do
    bindings[#bindings + 1] = { action[1], action[2] }
  end
  table.sort(bindings, function(left, right) return left[1] < right[1] end)
  renderer.add_highlighted('Bindings: ', 'Keyword')
  for index, binding in ipairs(bindings) do
    if index > 1 then renderer.add('  ·  ') end
    renderer.add_highlighted(binding[1], 'Constant')
    renderer.add(' ' .. binding[2])
  end
  renderer.add('\n')
end

local function insert_catalog_details(renderer, type_)
  local catalog = entity_catalog_data[type_]
  if not catalog then return end
  local details = deepcopy_table(catalog)
  local namespaces = catalog.namespaces
  details.namespaces = nil
  details.namespace_count = type(namespaces) == 'table' and #namespaces or 0
  insert_grouped_properties(renderer, details)
end

local function render_entity_lines(type_, id)
  local data, resolved_id = recover_entity(type_, id)
  local display_fn = display_functions[type_]
  local name = (display_fn and display_fn(data)) or value_to_string(resolved_id) or tostring(resolved_id)
  local renderer = new_renderer()
  renderer.add_highlighted(name, 'Title')
  renderer.add('\n')
  insert_binding_legend(renderer, type_)
  local short_type = tostring(type_):gsub('^pmd%-', '')
  renderer.add_highlighted(property_label(short_type) .. ' · ' .. tostring(resolved_id), 'Comment')
  renderer.add('\n\n')
  insert_grouped_properties(renderer, data)
  insert_catalog_details(renderer, type_)
  return renderer.finish()
end

-- Detail buffers --------------------------------------------------------------

local function close_current_window()
  local wins = vim.api.nvim_list_wins()
  if #wins > 1 then
    vim.cmd('close')
  else
    vim.cmd('enew')
  end
end

local function open_detail_buffer(type_, id)
  local data, resolved_id = recover_entity(type_, id)
  local display_fn = display_functions[type_]
  local name = (display_fn and display_fn(data)) or value_to_string(resolved_id) or tostring(resolved_id)
  local short_type = property_label(tostring(type_):gsub('^pmd%-', ''))
  local buffer_name = string.format('*PMD %s: %s [%s]*', short_type, name, tostring(resolved_id))
  local buf = detail_buffers[buffer_name]
  if not (buf and vim.api.nvim_buf_is_valid(buf)) then
    buf = vim.api.nvim_create_buf(false, false)
    pcall(vim.api.nvim_buf_set_name, buf, buffer_name)
    vim.bo[buf].buftype = 'nofile'
    vim.bo[buf].bufhidden = 'hide'
    vim.bo[buf].swapfile = false
    vim.bo[buf].undolevels = -1
    vim.bo[buf].filetype = 'pmd-item'
    vim.bo[buf].modifiable = false
    vim.keymap.set('n', 'q', close_current_window,
      { buffer = buf, nowait = true, silent = true, desc = 'Close detail buffer' })
    for _, action in ipairs(action_maps[type_] or {}) do
      vim.keymap.set('n', action[1], function()
        local ok, err = pcall(action[3], vim.b[buf].pmd_item_id)
        if not ok then vim.notify(tostring(err), vim.log.levels.ERROR) end
      end, { buffer = buf, nowait = true, silent = true, desc = action[2] })
    end
    detail_buffers[buffer_name] = buf
  end
  vim.b[buf].pmd_item_type = type_
  vim.b[buf].pmd_item_id = resolved_id
  vim.b[buf].pmd_item_short_type = short_type

  local lines, highlights = render_entity_lines(type_, resolved_id)
  vim.bo[buf].modifiable = true
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].modified = false
  vim.bo[buf].modifiable = false
  apply_highlights(buf, detail_namespace, highlights)

  local win = vim.fn.win_findbuf(buf)[1]
  if win then
    vim.api.nvim_set_current_win(win)
  else
    vim.cmd('split')
    win = vim.api.nvim_get_current_win()
    vim.api.nvim_win_set_buf(win, buf)
  end
  vim.wo[win].wrap = true
  vim.api.nvim_set_current_win(win)
  vim.api.nvim_win_set_cursor(win, { 1, 0 })
end

-- MiniPick picker -------------------------------------------------------------

local function make_show()
  return function(buf_id, items, query, picker_opts)
    local display_items = {}
    for index, item in ipairs(items) do
      display_items[index] = { text = item.display or item.text }
    end
    get_minipick().default_show(buf_id, display_items, query, picker_opts)
    vim.api.nvim_buf_clear_namespace(buf_id, pick_namespace, 0, -1)
    for row, item in ipairs(items) do
      for _, span in ipairs(item.spans or {}) do
        pcall(vim.api.nvim_buf_set_extmark, buf_id, pick_namespace, row - 1, span.col, {
          end_row = row - 1,
          end_col = span.end_col,
          hl_group = span.hl,
          hl_mode = 'combine',
          priority = 100,
        })
      end
    end
  end
end

local function pick_entity(type_, candidates, prompt)
  local MiniPick = get_minipick()
  MiniPick.start({
    source = {
      name = prompt,
      items = candidates,
      show = make_show(),
      preview = function(buf_id, item)
        if not vim.api.nvim_buf_is_valid(buf_id) then return end
        local ok, lines, highlights = pcall(render_entity_lines, item.type, item.id)
        if not ok then
          vim.api.nvim_buf_set_lines(buf_id, 0, -1, false, { tostring(lines) })
          return
        end
        vim.api.nvim_buf_set_lines(buf_id, 0, -1, false, lines)
        apply_highlights(buf_id, preview_namespace, highlights)
      end,
      choose = function(item)
        vim.schedule(function()
          local ok, err = pcall(open_detail_buffer, item.type, item.id)
          if not ok then vim.notify(tostring(err), vim.log.levels.ERROR) end
        end)
        return false
      end,
    },
  })
end

local function with_cache_control(force, fn)
  local previous = force_cache_refresh
  force_cache_refresh = force and true or false
  local ok, result = pcall(fn)
  force_cache_refresh = previous
  if not ok then error(result, 0) end
  return result
end

local function projects_impl(force)
  local candidates = with_cache_control(force, projects_candidates)
  pick_entity(TYPES.project, candidates, 'PMD Projects')
end

local function teams_impl(force)
  local candidates = with_cache_control(force, teams_candidates)
  pick_entity(TYPES.team, candidates, 'PMD Teams')
end

local function servicegroups_impl(force)
  local candidates = with_cache_control(force, servicegroups_candidates)
  pick_entity(TYPES.service_group, candidates, 'PMD ServiceGroup')
end

local function people_impl(force)
  local candidates = with_cache_control(force, people_candidates)
  pick_entity(TYPES.people, candidates, 'PMD People')
end

local function amqp_catalog_impl(force)
  local candidates = with_cache_control(force, amqp_candidates)
  pick_entity(TYPES.amqp_namespace, candidates, 'PMD AMQP Namespace')
end

local function cache_clear_impl()
  entities_data = {}
  entity_catalog_data = {}
  vim.notify('PMD cache cleared.', vim.log.levels.INFO)
end

function M.projects(force) return projects_impl(force) end
function M.teams(force) return teams_impl(force) end
function M.servicegroups(force) return servicegroups_impl(force) end
function M.people(force) return people_impl(force) end
function M.amqp_catalog(force) return amqp_catalog_impl(force) end
function M.cache_clear() return cache_clear_impl() end

local function register_command(name, fn, desc)
  pcall(vim.api.nvim_del_user_command, name)
  vim.api.nvim_create_user_command(name, fn, { desc = desc, force = true })
end

function M.setup(user_opts)
  opts = vim.tbl_deep_extend('force', opts, user_opts or {})

  M.projects = guarded(projects_impl)
  M.teams = guarded(teams_impl)
  M.servicegroups = guarded(servicegroups_impl)
  M.people = guarded(people_impl)
  M.amqp_catalog = guarded(amqp_catalog_impl)
  M.cache_clear = guarded(cache_clear_impl)

  register_command('PMDProjects', function(cmd) M.projects(cmd.bang) end,
    'Select a PMD project (bang refreshes the cache)')
  register_command('PMDTeams', function(cmd) M.teams(cmd.bang) end,
    'Select a PMD team (bang refreshes the cache)')
  register_command('PMDPeople', function(cmd) M.people(cmd.bang) end,
    'Select a PMD person (bang refreshes the cache)')
  register_command('PMDServiceGroups', function(cmd) M.servicegroups(cmd.bang) end,
    'Select a PMD service group (bang refreshes the cache)')
  register_command('PMDAMQPCatalog', function(cmd) M.amqp_catalog(cmd.bang) end,
    'Select a PMD AMQP namespace (bang refreshes the cache)')
  register_command('PMDCacheClear', function() M.cache_clear() end,
    'Clear the PMD cache for all entity types')
end

return M
