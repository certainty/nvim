-- Kanagawa Dragon with the black surfaces used by the daily Helix configuration.
Config.now(function()
  require('modus-themes').setup({
    style = 'modus_operandi',
    variant = 'tinted',
    line_nr_column_background = false,
    sign_column_background = false,
  })
  vim.cmd.colorscheme('modus')

  -- Match error diagnostics to Kanagawa Dragon's muted red used for exceptions.
  local diagnostic_error = '#c4746e'
  for _, group in ipairs({
    'DiagnosticError',
    'DiagnosticFloatingError',
    'DiagnosticSignError',
    'DiagnosticVirtualLinesError',
    'DiagnosticVirtualTextError',
  }) do
    vim.api.nvim_set_hl(0, group, { fg = diagnostic_error })
  end
  vim.api.nvim_set_hl(0, 'DiagnosticUnderlineError', {
    sp = diagnostic_error,
    undercurl = true,
  })
end)
