-- PMD project metadata (port of ~/.emacs.d/user-lisp/consult-pmd.el) =========

if Config.pmd_enabled ~= false then
  local pmd = require('consult_pmd')
  pmd.setup({
    base_url = Config.pmd_base_url,
    api_key = Config.pmd_api_key,
    auth_source_user = Config.pmd_auth_source_user,
    cache_duration = Config.pmd_cache_duration,
    code_path = Config.pmd_code_path,
    code_temp_path = Config.pmd_code_temp_path,
    amqp_catalog_url = Config.pmd_amqp_catalog_url,
    project_local_target_path_function = Config.pmd_project_local_target_path_function,
  })

  local function map(lhs, rhs, desc)
    vim.keymap.set('n', lhs, rhs, { desc = desc })
  end

  map('<Leader>,,', pmd.projects, 'PMD projects')
  map('<Leader>,t', pmd.teams, 'PMD teams')
  map('<Leader>,p', pmd.people, 'PMD people')
  map('<Leader>,s', pmd.servicegroups, 'PMD service groups')
  map('<Leader>,a', pmd.amqp_catalog, 'PMD AMQP catalog')
  map('<Leader>,c', pmd.cache_clear, 'PMD cache clear')

  table.insert(Config.leader_group_clues, { mode = 'n', keys = '<Leader>,', desc = '+PMD' })
end
