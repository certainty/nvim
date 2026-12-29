-- Lightweight Denote-style notes for this config.
--
-- Matches Denote's default file-naming scheme:
--   YYYYMMDDTHHMMSS--title__keyword1_keyword2.org
-- and adds an org.nvim `denote:` link type so links follow identifiers even
-- after a note's title or keywords change.

local M = {}

local function notify(msg, level)
  vim.notify('denote: ' .. msg, level or vim.log.levels.WARN)
end

local function trim(s)
  return (s:gsub('^%s+', ''):gsub('%s+$', ''))
end

local function extension()
  return Config.denote_extension or '.org'
end

function M.directory()
  local dir = Config.denote_directory or Config.notes_directory or Config.org_directory or '~/org'
  return vim.fs.normalize(vim.fn.expand(dir))
end

-- Naming ---------------------------------------------------------------------

function M.slugify_title(title)
  local s = title:lower()
  s = s:gsub('[^%w%s_%-]', '')
  s = s:gsub('[%s_]+', '-')
  s = s:gsub('%-+', '-')
  s = s:gsub('^%-+', ''):gsub('%-+$', '')
  return s
end

function M.slugify_keyword(keyword)
  return keyword:lower():gsub('[^%w]', '')
end

function M.slugify_signature(signature)
  local s = signature:lower()
  s = s:gsub('[^%w%s_=%-]', '')
  s = s:gsub('[%s_]+', '=')
  s = s:gsub('=+', '=')
  s = s:gsub('^=', ''):gsub('=$', '')
  return s
end

function M.parse_keywords(input)
  local keywords, seen = {}, {}
  for word in (input or ''):gmatch('[^%s,]+') do
    local slug = M.slugify_keyword(word)
    if slug ~= '' and not seen[slug] then
      seen[slug] = true
      keywords[#keywords + 1] = slug
    end
  end
  return keywords
end

local default_known_keywords = { 'emacs', 'philosophy', 'politics', 'economics' }

function M.keyword_candidates()
  local result, seen = {}, {}
  local function add(word)
    local slug = M.slugify_keyword(word)
    if slug ~= '' and not seen[slug] then
      seen[slug] = true
      result[#result + 1] = slug
    end
  end

  if Config.denote_infer_keywords ~= false then
    for _, path in ipairs(M.list_notes()) do
      local parsed = M.parse_filename(path)
      if parsed then
        for _, kw in ipairs(parsed.keywords) do add(kw) end
      end
    end
  end
  for _, kw in ipairs(Config.denote_known_keywords or default_known_keywords) do
    add(kw)
  end
  table.sort(result)
  return result
end

local function prompt_keywords(default, on_accept)
  local candidates = M.keyword_candidates()
  local function fallback()
    vim.ui.input({ prompt = 'Keywords (space separated): ', default = default or '' }, function(input)
      if input ~= nil then on_accept(input) end
    end)
  end

  local ok, mini_input = pcall(require, 'mini.input')
  if not ok then
    fallback()
    return
  end

  local function complete(state, method)
    if method ~= '' and method ~= 'keyword' then
      return mini_input.default_complete(state, method)
    end
    local text = vim.fn.strcharpart(state.input, 0, state.caret - 1)
    local base = text:match('([^%s,]*)$') or ''
    local prefix = base:lower()
    local items = {}
    for _, kw in ipairs(candidates) do
      if prefix == '' or vim.startswith(kw, prefix) then
        items[#items + 1] = kw
      end
    end
    state.complete = { base = base, items = items }
  end

  local input = mini_input.get({
    prompt = 'Keywords (space/comma separated, Tab completes): ',
    completion = 'keyword',
    init_keys = { default or '' },
    handlers = { complete = complete },
  })
  if input ~= nil then on_accept(input) end
end

function M.format_filename(parts)
  local name = parts.identifier
  if parts.signature and parts.signature ~= '' then
    name = name .. '==' .. parts.signature
  end
  if parts.title and parts.title ~= '' then
    name = name .. '--' .. parts.title
  end
  if parts.keywords and #parts.keywords > 0 then
    name = name .. '__' .. table.concat(parts.keywords, '_')
  end
  return name .. (parts.extension or extension())
end

function M.is_denote_filename(name)
  return vim.fs.basename(name):match('^%d%d%d%d%d%d%d%dT%d%d%d%d%d%d') ~= nil
end

function M.parse_filename(path)
  local base = vim.fs.basename(path)
  local identifier, rest = base:match('^(%d%d%d%d%d%d%d%dT%d%d%d%d%d%d)(.*)$')
  if not identifier then return nil end

  local ext = rest:match('(%.[%w]+)$') or extension()
  local stem = rest:sub(1, #rest - #ext)

  local signature
  if stem:sub(1, 2) == '==' then
    local sig, remainder = stem:match('^==([^%-_]+)(.*)$')
    if sig then
      signature, stem = sig, remainder
    end
  end

  local title = ''
  if stem:sub(1, 2) == '--' then
    local t, remainder = stem:match('^%-%-(.-)(__.*)$')
    if t then
      title, stem = t, remainder
    else
      title, stem = stem:sub(3), ''
    end
  end

  local keywords = {}
  if stem:sub(1, 2) == '__' then
    for kw in stem:sub(3):gmatch('[^_]+') do
      keywords[#keywords + 1] = kw
    end
  end

  return {
    identifier = identifier,
    signature = signature,
    title = title,
    keywords = keywords,
    extension = ext,
  }
end

local function unique_identifier()
  local dir = M.directory()
  local t = os.time()
  while true do
    local id = os.date('%Y%m%dT%H%M%S', t)
    if #vim.fn.globpath(dir, id .. '*', false, true) == 0 then return id end
    t = t + 1
  end
end

-- Note content ---------------------------------------------------------------

function M.note_title(path)
  local ok, lines = pcall(vim.fn.readfile, path, '', 12)
  if ok then
    for _, line in ipairs(lines) do
      local title = line:match('^#%+[Tt][Ii][Tt][Ll][Ee]:%s*(.+)$')
      if title and trim(title) ~= '' then return trim(title) end
    end
  end
  local parsed = M.parse_filename(path)
  if parsed and parsed.title ~= '' then return parsed.title:gsub('-', ' ') end
  return vim.fs.basename(path)
end

function M.note_description(path)
  local parsed = M.parse_filename(path)
  local signature = parsed and parsed.signature or nil
  local title = M.note_title(path)
  if signature and signature ~= '' and title and title ~= '' then
    return signature .. '  ' .. title
  elseif title and title ~= '' then
    return title
  elseif signature and signature ~= '' then
    return signature
  end
  return parsed and parsed.identifier or vim.fs.basename(path)
end

local function find_org_files(predicate)
  local dir = M.directory()
  if vim.fn.isdirectory(dir) == 0 then return {} end
  local files = vim.fs.find(predicate, { path = dir, type = 'file', limit = math.huge })
  table.sort(files)
  return files
end

local function list_org_files()
  return find_org_files(function(name) return name:match('%.org$') ~= nil end)
end

function M.list_notes()
  return find_org_files(function(name)
    return name:match('%.org$') ~= nil and M.is_denote_filename(name)
  end)
end

local function current_identifier()
  local path = vim.api.nvim_buf_get_name(0)
  if path == '' then return nil, nil end
  path = vim.fs.normalize(path)
  local parsed = M.parse_filename(path)
  if parsed then return parsed.identifier, path end
  local ok, lines = pcall(vim.fn.readfile, path, '', 20)
  if ok then
    for _, line in ipairs(lines) do
      local id = line:match('^#%+[Ii][Dd][Ee][Nn][Tt][Ii][Ff][Ii][Ee][Rr]:%s*(%S+)')
      if id then return id, path end
    end
  end
  return nil, path
end

function M.find_by_identifier(identifier)
  local notes = {}
  for _, path in ipairs(M.list_notes()) do
    if vim.fs.basename(path):sub(1, #identifier) == identifier then
      notes[#notes + 1] = path
    end
  end
  if #notes > 1 then
    notify('more than one note has identifier ' .. identifier)
  end
  return notes[1]
end

local function frontmatter_lines(title, keywords, identifier, signature)
  local lines = {
    '#+title:      ' .. title,
    '#+date:       ' .. os.date('[%Y-%m-%d %a %H:%M]'),
    '#+filetags:   ' .. (#keywords > 0 and (':' .. table.concat(keywords, ':') .. ':') or ''),
    '#+identifier: ' .. identifier,
  }
  if signature and signature ~= '' then
    lines[#lines + 1] = '#+signature:  ' .. signature
  end
  lines[#lines + 1] = ''
  return lines
end

-- Actions --------------------------------------------------------------------

function M.new_note(opts)
  opts = opts or {}
  local function create(title, keywords_input)
    if title == nil then return end
    title = trim(title)
    if title == '' then title = 'untitled' end
    local slug = M.slugify_title(title)
    if slug == '' then slug = 'untitled' end
    local keywords = M.parse_keywords(keywords_input or '')
    local signature = opts.signature and M.slugify_signature(opts.signature) or nil
    if signature == '' then signature = nil end
    local id = unique_identifier()
    local filename = M.format_filename({
      identifier = id,
      signature = signature,
      title = slug,
      keywords = keywords,
      extension = extension(),
    })
    local dir = M.directory()
    local path = vim.fs.joinpath(dir, filename)
    vim.fn.mkdir(dir, 'p')
    local lines = frontmatter_lines(title, keywords, id, signature)
    if vim.fn.writefile(lines, path) ~= 0 then
      notify('could not write ' .. path, vim.log.levels.ERROR)
      return
    end
    vim.cmd.edit(vim.fn.fnameescape(path))
    vim.api.nvim_win_set_cursor(0, { vim.api.nvim_buf_line_count(0), 0 })
    vim.cmd('startinsert!')
  end

  if opts.title ~= nil then
    create(opts.title, opts.keywords or '')
    return
  end
  vim.ui.input({ prompt = 'Title: ' }, function(title)
    if title == nil then return end
    prompt_keywords('', function(keywords)
      if keywords == nil then return end
      create(title, keywords)
    end)
  end)
end

--- Return a chosen Denote note item synchronously (via MiniPick).
function M.pick_note(opts)
  opts = opts or {}
  local items = {}
  for _, path in ipairs(M.list_notes()) do
    local parsed = M.parse_filename(path)
    if parsed then
      local title = M.note_title(path)
      local kw = #parsed.keywords > 0 and ('  [' .. table.concat(parsed.keywords, ' ') .. ']') or ''
      items[#items + 1] = {
        text = string.format('%s%s  %s', title, kw, parsed.identifier),
        path = path,
        parsed = parsed,
        title = title,
      }
    end
  end
  if #items == 0 then
    notify('no notes in ' .. M.directory())
    return nil
  end
  local chosen
  require('mini.pick').start({
    source = {
      name = opts.prompt or 'Denote notes',
      items = items,
      choose = function(item)
        chosen = item
        return item
      end,
    },
  })
  return chosen
end

function M.insert_link()
  local item = M.pick_note({ prompt = 'Insert Denote link' })
  if not item then return end
  local id = item.parsed.identifier
  local desc = M.note_description(item.path)
  local link = string.format('[[denote:%s][%s]]', id, desc)
  local row = vim.api.nvim_win_get_cursor(0)[1] - 1
  local line = vim.api.nvim_get_current_line()
  local col = math.min(vim.fn.col('.'), #line)
  vim.api.nvim_buf_set_text(0, row, col, row, col, { link })
  vim.api.nvim_win_set_cursor(0, { row + 1, col + #link })
end

function M.rename_current()
  local path = vim.fs.normalize(vim.api.nvim_buf_get_name(0))
  local parsed = M.parse_filename(path)
  if not parsed then
    notify('current buffer is not a Denote note')
    return
  end
  local old_title = M.note_title(path)
  local old_keywords = table.concat(parsed.keywords, ' ')

  vim.ui.input({ prompt = 'Title: ', default = old_title }, function(title)
    if title == nil then return end
    title = trim(title)
    if title == '' then title = 'untitled' end
    prompt_keywords(old_keywords, function(keywords)
      if keywords == nil then return end
      local slug = M.slugify_title(title)
      if slug == '' then slug = 'untitled' end
      local kw = M.parse_keywords(keywords)
      local new_path = vim.fs.joinpath(vim.fs.dirname(path), M.format_filename({
        identifier = parsed.identifier,
        signature = parsed.signature,
        title = slug,
        keywords = kw,
        extension = parsed.extension,
      }))
      if new_path == path then return end
      if vim.fn.rename(path, new_path) ~= 0 then
        notify('could not rename to ' .. new_path, vim.log.levels.ERROR)
        return
      end

      local lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
      local found_title, found_keywords, found_signature = false, false, false
      local out = {}
      for _, line in ipairs(lines) do
        if line:match('^#%+[Tt][Ii][Tt][Ll][Ee]:') then
          out[#out + 1] = '#+title:      ' .. title
          found_title = true
        elseif line:match('^#%+[Ff][Ii][Ll][Ee][Tt][Aa][Gg][Ss]:') then
          local value = #kw > 0 and (':' .. table.concat(kw, ':') .. ':') or ''
          out[#out + 1] = '#+filetags:   ' .. value
          found_keywords = true
        elseif line:match('^#%+[Ss][Ii][Gg][Nn][Aa][Tt][Uu][Rr][Ee]:') then
          if parsed.signature and parsed.signature ~= '' then
            out[#out + 1] = '#+signature:  ' .. parsed.signature
          end
          found_signature = true
        else
          out[#out + 1] = line
        end
      end
      if not found_title then table.insert(out, 1, '#+title:      ' .. title) end
      if not found_keywords then
        table.insert(out, math.min(3, #out + 1), '#+filetags:   ' .. (#kw > 0 and (':' .. table.concat(kw, ':') .. ':') or ''))
      end
      if not found_signature and parsed.signature and parsed.signature ~= '' then
        table.insert(out, math.min(5, #out + 1), '#+signature:  ' .. parsed.signature)
      end
      lines = out

      if vim.fn.writefile(lines, new_path) ~= 0 then
        notify('could not write ' .. new_path, vim.log.levels.ERROR)
        return
      end
      vim.cmd('silent keepalt file ' .. vim.fn.fnameescape(new_path))
      vim.api.nvim_buf_set_lines(0, 0, -1, false, lines)
      vim.bo.modified = false
    end)
  end)
end

function M.backlinks()
  local identifier, current_path = current_identifier()
  if not identifier then
    notify('current buffer is not a Denote note')
    return
  end

  local dir = M.directory()
  local prefix = dir .. '/'
  local needle = 'denote:' .. identifier
  local items = {}

  for _, path in ipairs(list_org_files()) do
    local lines
    if current_path and vim.fs.normalize(path) == current_path then
      lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
    else
      local ok, read = pcall(vim.fn.readfile, path)
      lines = ok and read or nil
    end
    if lines then
      for lnum, line in ipairs(lines) do
        local init = 1
        while true do
          local s = line:find(needle, init, true)
          if not s then break end
          local after = line:sub(s + #needle, s + #needle)
          if after == '' or not after:match('%d') then
            local rel = vim.startswith(path, prefix) and path:sub(#prefix + 1) or vim.fs.basename(path)
            items[#items + 1] = {
              text = string.format('%s:%d: %s', rel, lnum, trim(line)),
              path = path,
              lnum = lnum,
              col = s,
            }
          end
          init = s + #needle
        end
      end
    end
  end

  if #items == 0 then
    notify('no backlinks to ' .. identifier, vim.log.levels.INFO)
    return
  end

  local pick = require('mini.pick')
  pick.start({
    source = {
      name = 'Backlinks: ' .. (M.note_title(current_path) or identifier),
      items = items,
      preview = function(buf_id, item)
        local ok, lines = pcall(vim.fn.readfile, item.path)
        if not ok then
          vim.api.nvim_buf_set_lines(buf_id, 0, -1, false, { 'Could not read ' .. item.path })
          return
        end
        local from = math.max(1, item.lnum - 4)
        local to = math.min(#lines, item.lnum + 4)
        local out = {}
        for i = from, to do
          out[#out + 1] = string.format('%s %4d │ %s', i == item.lnum and '>' or ' ', i, lines[i])
        end
        vim.api.nvim_buf_set_lines(buf_id, 0, -1, false, out)
      end,
      choose = function(item)
        local target = pick.get_picker_state().windows.target
        vim.api.nvim_win_call(target, function()
          vim.cmd.edit(vim.fn.fnameescape(item.path))
          vim.api.nvim_win_set_cursor(0, { item.lnum, math.max(item.col - 1, 0) })
        end)
        return false
      end,
    },
  })
end

-- org.nvim link integration --------------------------------------------------

local function current_heading_info()
  local row = vim.api.nvim_win_get_cursor(0)[1]
  local lines = vim.api.nvim_buf_get_lines(0, 0, row, false)
  local heading, custom_id
  for i = #lines, 1, -1 do
    local h = lines[i]:match('^%*+%s+(.*)$')
    if h then
      heading = trim(h:gsub('%s+:[%w_@#%%:]+:%s*$', ''))
      for j = i + 1, #lines do
        local id = lines[j]:match('^%s*:CUSTOM_ID:%s*(%S+)')
        if id then
          custom_id = id
          break
        end
      end
      break
    end
  end
  return heading, custom_id
end

function M.org_link_type()
  return {
    store = function()
      local path = vim.api.nvim_buf_get_name(0)
      if path == '' then return nil end
      path = vim.fs.normalize(path)
      local parsed = M.parse_filename(path)
      if not parsed then return nil end
      local link = 'denote:' .. parsed.identifier
      local heading_mode = Config.denote_org_store_link_to_heading
      if heading_mode and vim.bo.filetype == 'org' then
        local heading, custom_id = current_heading_info()
        if heading_mode == 'id' and custom_id then
          link = link .. '::#' .. custom_id
        elseif heading and heading ~= '' then
          link = link .. '::*' .. heading
        end
      end
      return {
        link = link,
        desc = M.note_description(path),
      }
    end,
    follow = function(path, _link, arg)
      arg = arg or 0
      local identifier, search = path:match('^([^:]*)::(.*)$')
      identifier = identifier or path
      local target = M.find_by_identifier(identifier)
      if not target then
        notify('no note found with identifier ' .. identifier, vim.log.levels.WARN)
        return false
      end
      local how = arg >= 16 and 'tab' or (arg > 0 and 'split' or nil)
      if how == 'split' then
        vim.cmd.split(vim.fn.fnameescape(target))
      elseif how == 'tab' then
        vim.cmd.tabedit(vim.fn.fnameescape(target))
      else
        vim.cmd.edit(vim.fn.fnameescape(target))
      end
      if search and search ~= '' then
        local term = search:gsub('^%*+%s*', ''):gsub('^#', '')
        if term ~= '' then
          vim.fn.search('\\V' .. vim.fn.escape(term, '\\'), 'w')
        end
      end
      return true
    end,
    complete = function()
      local item = M.pick_note({ prompt = 'Denote link' })
      if not item then return nil end
      return 'denote:' .. item.parsed.identifier
    end,
    insert_description = function(link, desc)
      if desc and desc ~= '' then return desc end
      local identifier = link:match('^denote:([^:]+)$')
      if not identifier then return nil end
      local target = M.find_by_identifier(identifier)
      return target and M.note_description(target) or identifier
    end,
  }
end

function M.setup()
  vim.api.nvim_create_user_command('DenoteNew', function()
    M.new_note()
  end, { desc = 'Create a new Denote-style note' })
  vim.api.nvim_create_user_command('DenoteLink', function()
    M.insert_link()
  end, { desc = 'Insert a link to a Denote note' })
  vim.api.nvim_create_user_command('DenoteRename', function()
    M.rename_current()
  end, { desc = 'Rename the current Denote note' })
  vim.api.nvim_create_user_command('DenoteBacklinks', function()
    M.backlinks()
  end, { desc = 'Show backlinks to the current Denote note' })
end

return M
