-- ┌───────────────┐
-- │ Neovide (GUI) │
-- └───────────────┘
--
-- This file configures Neovide - a GPU powered GUI frontend for Neovim
-- (https://neovide.dev). It is the only plugin-like thing here that is not
-- installed by `vim.pack`: Neovide is the executable which starts Neovim.
--
-- Most settings are global variables with `neovide` prefix, which Neovide reads
-- and applies dynamically. They are meaningless (and ignored) in terminal
-- Neovim, but to avoid setting GUI-only things elsewhere, everything here is
-- guarded by `g:neovide` which only exists inside Neovide.
--
-- See also:
-- - https://neovide.dev/configuration.html - all options with descriptions
-- - https://neovide.dev/config-file.html - Neovide's own 'config.toml'

if not vim.g.neovide then return end

-- NOTE: The font lives outside of this config, in Neovide's own
-- '~/.config/neovide/config.toml' (managed in the `boxconfig` repository). Do
-- not set `guifont` here: an explicitly set `guifont` takes precedence over
-- that file and silently makes it dead.

Config.now(function()
  -- Cursor ===================================================================
  --
  -- By default Neovide glides the cursor towards its destination, leaves a
  -- trailing echo, adds a delay after typing, and can throw particles around.
  -- All of it is turned off here: the cursor is exactly where Neovide thinks
  -- Neovim put it, which is what makes terminal Neovim feel precise.
  vim.g.neovide_cursor_animation_length = 0 -- Travel animation, 0 disables it
  vim.g.neovide_cursor_short_animation_length = 0 -- 1-2 cell moves, like typing
  vim.g.neovide_cursor_trail_size = 0 -- How far the back of cursor trails
  vim.g.neovide_cursor_animate_in_insert_mode = false -- Instant jump on `i`, `a`, ...
  vim.g.neovide_cursor_animate_command_line = false -- No editor <-> command line glide
  vim.g.neovide_cursor_vfx_mode = '' -- No particles: railgun, pixiedust, ripple, ...
  vim.g.neovide_cursor_smooth_blink = false -- Hard on/off blink, if blinking is on

  -- Scrolling and windows =====================================================
  --
  -- Scroll animation (unlike cursor animation) improves orientation: the eye
  -- can follow where the text went after `CTRL-D` or a search jump. Keep it
  -- short so it stays responsive; set to 0 to snap instantly.
  vim.g.neovide_scroll_animation_length = 0.1
  vim.g.neovide_scroll_animation_far_lines = 1 -- Animate only the last line of long jumps
  vim.g.neovide_position_animation_length = 0 -- Splits/windows appear instantly

  -- Mouse ====================================================================
  vim.g.neovide_hide_mouse_when_typing = true

  -- Zoom =====================================================================
  --
  -- Neovide allows scaling the whole UI without changing the font. Handy for
  -- screen sharing, small laptop screens, and checking alignment of a long line.
  Config.neovide_scale = function(delta)
    local scale = (vim.g.neovide_scale_factor or 1.0) + delta
    -- Round to avoid floating point dust piling up ("1.3000000000000003")
    vim.g.neovide_scale_factor = math.floor(math.min(math.max(scale, 0.5), 3.0) * 100 + 0.5) / 100
  end

  vim.keymap.set('n', '<C-=>', function() Config.neovide_scale(0.1) end, { desc = 'Zoom in' })
  vim.keymap.set('n', '<C-->', function() Config.neovide_scale(-0.1) end, { desc = 'Zoom out' })
  vim.keymap.set('n', '<C-0>', function() vim.g.neovide_scale_factor = 1.0 end, { desc = 'Reset zoom' })
end)
