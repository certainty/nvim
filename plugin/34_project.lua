-- Project switching (cd-project.nvim) ========================================

Config.now(function()
  vim.pack.add({ 'https://github.com/LintaoAmons/cd-project.nvim' })

  local ok, cd_project = pcall(require, 'cd-project')
  if not ok then return end

  local state_dir = vim.fn.stdpath('state')
  vim.fn.mkdir(state_dir, 'p')

  local hooks = {}
  if Config.mise_sync ~= false then
    local mise = require('mise')
    mise.setup()
    hooks = {
      {
        callback = function(dir) mise.sync(dir) end,
        trigger_point = 'BEFORE_CD',
      },
    }
  end

  cd_project.setup({
    projects_config_filepath = vim.fs.normalize(state_dir .. '/cd-project.nvim.json'),
    projects_picker = 'vim-ui', -- rendered by MiniPick via vim.ui.select override
    auto_register_project = true,
    hooks = hooks,
  })
end)

local function map(lhs, rhs, desc)
  vim.keymap.set('n', lhs, rhs, { desc = desc })
end

map('<Leader>pp', '<Cmd>CdProject<CR>', 'Switch project')
map('<Leader>pb', '<Cmd>CdProjectBack<CR>', 'Switch back to previous project')
map('<Leader>pa', '<Cmd>CdProjectAdd<CR>', 'Add current project')
map('<Leader>pm', '<Cmd>CdProjectManualAdd<CR>', 'Manually add project')
map('<Leader>ps', '<Cmd>CdProjectScan<CR>', 'Scan directory for projects')
map('<Leader>px', '<Cmd>CdProjectPrune<CR>', 'Prune missing projects')
