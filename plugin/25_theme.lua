-- System-following theme: Modus Operandi (tinted) on light, Modus Vivendi on
-- dark. Works on macOS and Linux by detecting the OS color scheme and keeping
-- `vim.o.background` in sync, which modus-themes' `style = 'auto'` then follows.

Config.sync_theme = function()
  local dark
  if vim.fn.has('mac') == 1 then
    -- macOS: `defaults` prints "Dark" only when dark appearance is active.
    local out = vim.fn.system("defaults read -g AppleInterfaceStyle 2>/dev/null")
    if vim.v.shell_error == 0 then dark = vim.trim(out) == 'Dark' end
  else
    -- Linux: GNOME reports `color-scheme` as `prefer-dark` in dark mode.
    local out = vim.fn.system("gsettings get org.gnome.desktop.interface color-scheme 2>/dev/null")
    if vim.v.shell_error == 0 then dark = vim.trim(out):find('prefer-dark', 1, true) ~= nil end
  end

  -- Fall back to the current value when detection is unavailable.
  if dark == nil then dark = vim.o.background == 'dark' end
  vim.o.background = dark and 'dark' or 'light'
end

Config.now(function()
  require('modus-themes').setup({
    style = 'auto',
    variants = {
      modus_operandi = 'tinted',
      modus_vivendi = 'default',
    },
    line_nr_column_background = false,
    sign_column_background = false,
    on_highlights = function(highlight, _)
      -- Keep the cursor visible regardless of background (the default white
      -- cursor is almost invisible on Modus Operandi's light background).
      highlight.Cursor = { reverse = true }
      highlight.CursorIM = { reverse = true }
      highlight.TermCursor = { reverse = true }
    end,
  })

  Config.sync_theme()
  vim.cmd.colorscheme('modus')

  -- Re-apply when `background` changes (e.g. `:set background=dark` or a
  -- terminal that syncs its own theme into Neovim).
  vim.api.nvim_create_autocmd('OptionSet', {
    pattern = 'background',
    callback = function() vim.cmd.colorscheme('modus') end,
  })
end)
