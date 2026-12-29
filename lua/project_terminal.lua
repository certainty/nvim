-- Project-scoped side terminal toggle (mirrors Emacs vterm-toggle).
--
-- Keeps one terminal per project root, opens it in a 33% right-side vertical
-- split, and hides/shows the terminal without killing its job.

local M = {}

local terminals = {} -- project root -> terminal buffer number

local function find_window(bufnr)
  if not bufnr or not vim.api.nvim_buf_is_valid(bufnr) then return nil end
  for _, win in ipairs(vim.api.nvim_list_wins()) do
    if vim.api.nvim_win_is_valid(win) and vim.api.nvim_win_get_buf(win) == bufnr then
      return win
    end
  end
  return nil
end

local function is_running(bufnr)
  if not bufnr or not vim.api.nvim_buf_is_valid(bufnr) then return false end
  if vim.bo[bufnr].buftype ~= 'terminal' then return false end
  local job = vim.b[bufnr].terminal_job_id
  if not job then return false end
  local ok, result = pcall(vim.fn.jobwait, { job }, 0)
  return ok and type(result) == 'table' and result[1] == -1
end

local function side_width()
  local columns = vim.o.columns
  local width = math.max(20, math.floor(columns * 0.33))
  return math.min(width, math.max(10, columns - 20))
end

local function open_side_window(root)
  vim.cmd('botright vsplit')
  local win = vim.api.nvim_get_current_win()
  vim.api.nvim_win_set_width(win, side_width())
  pcall(vim.cmd, 'lcd ' .. vim.fn.fnameescape(root))
  return win
end

local function hide_window(win)
  if #vim.api.nvim_list_wins() > 1 and pcall(vim.api.nvim_win_hide, win) then return end
  vim.api.nvim_set_current_win(win)
  vim.cmd('enew')
end

--- Toggle the project terminal for ROOT in a right-side split.
---@param root string
function M.toggle(root)
  root = vim.fs.normalize(root)
  local buf = terminals[root]
  if buf and not vim.api.nvim_buf_is_valid(buf) then
    buf = nil
    terminals[root] = nil
  end

  if buf then
    local win = find_window(buf)
    if win then
      hide_window(win)
      return
    end
    if is_running(buf) then
      local newwin = open_side_window(root)
      vim.api.nvim_win_set_buf(newwin, buf)
      vim.cmd('startinsert')
      return
    end
    pcall(vim.api.nvim_buf_delete, buf, { force = true })
    terminals[root] = nil
  end

  local win = open_side_window(root)
  local ok, err = pcall(vim.cmd, 'terminal')
  if not ok then
    pcall(vim.api.nvim_win_close, win, true)
    vim.notify('project-terminal: ' .. tostring(err), vim.log.levels.ERROR)
    return
  end
  local newbuf = vim.api.nvim_get_current_buf()
  vim.bo[newbuf].bufhidden = 'hide'
  terminals[root] = newbuf
end

return M
