-- ┌─────────────────────────┐
-- │ Plugins outside of MINI │
-- └─────────────────────────┘
--
-- This file contains installation and configuration of plugins outside of MINI.
-- They significantly improve user experience in a way not yet possible with MINI.
-- These are mostly plugins that provide programming language specific behavior.
--
-- Use this file to install and configure other such plugins.

-- Make concise helpers for installing/adding plugins in two stages
local add = vim.pack.add
local now_if_args, later = Config.now_if_args, Config.later

-- Completion ================================================================

now_if_args(function()
  add({ {
    src = 'https://github.com/Saghen/blink.cmp',
    version = vim.version.range('1.*'),
  } })

  local ok, blink = pcall(require, 'blink.cmp')
  if not ok then return end

  blink.setup({
    completion = {
      ghost_text = { enabled = true, show_with_menu = false },
      menu = { auto_show = false },
    },
    sources = {
      default = { 'lsp', 'path', 'snippets', 'buffer' },
      providers = {
        swank = {
          name = 'Swank',
          module = 'swank.blink_source',
        },
      },
      per_filetype = {
        lisp = { 'swank', 'lsp', 'snippets', 'buffer' },
      },
    },
  })

  vim.lsp.config('*', { capabilities = blink.get_lsp_capabilities() })
end)

-- File explorer ==============================================================

later(function()
  add({ 'https://github.com/stevearc/oil.nvim' })

  require('oil').setup({
    default_file_explorer = true,
    columns = { 'icon' },
    skip_confirm_for_simple_edits = false,
    prompt_save_on_select_new_entry = true,
    lsp_file_methods = { enabled = true },
    view_options = { show_hidden = false },
    keymaps = {
      ['-'] = 'actions.parent',
      ['^'] = 'actions.parent',
      ['q'] = 'actions.close',
    },
  })
end)

-- Code outline ==============================================================

Config.later(function()
  add({ 'https://github.com/stevearc/aerial.nvim' })

  Config.aerial_kinds = {
    'Class',
    'Constructor',
    'Enum',
    'Function',
    'Interface',
    'Module',
    'Method',
    'Struct',
  }

  local icons = {}
  local mini_icons = require('mini.icons')
  for _, kind in ipairs(Config.aerial_kinds) do
    icons[kind] = mini_icons.get('lsp', kind)
  end

  Config.aerial_config = {
    backends = { 'treesitter', 'lsp', 'markdown', 'man' },
    filter_kind = Config.aerial_kinds,
    highlight_mode = 'last',
    highlight_on_hover = true,
    highlight_closest = true,
    autojump = true,
    open_automatic = false,
    layout = {
      default_direction = 'left',
      min_width = 28,
      placement = 'edge',
    },
    icons = icons,
  }

  require('aerial').setup(Config.aerial_config)
end)

-- Markdown renderer =========================================================

later(function()
  add({ 'https://github.com/MeanderingProgrammer/render-markdown.nvim' })

  require('render-markdown').setup({
    enabled = true,
    file_types = { 'markdown' },
    anti_conceal = { enabled = true },
    heading = {
      position = 'inline',
      width = 'block',
      border = true,
    },
    checkbox = {
      unchecked = { icon = '󰄱 ' },
      checked = { icon = '󰱒 ' },
    },
    code = {
      sign = false,
      width = 'block',
      border = 'thick',
      right_pad = 1,
    },
    completions = { blink = { enabled = true } },
    win_options = {
      conceallevel = { default = vim.o.conceallevel, rendered = 3 },
      concealcursor = { default = vim.o.concealcursor, rendered = '' },
    },
  })
end)

-- Org mode ==================================================================

later(function()
  add({ 'https://github.com/xheisenbugx/org.nvim' })

  local ok, org = pcall(require, 'org')
  if not ok then return end

  local notes = Config.org_default_notes_file or '~/org/inbox.org'
  local localleader = vim.g.maplocalleader or ','
  local denote = require('denote')
  org.setup({
    org_directory = Config.org_directory or '~/org',
    agenda_files = Config.org_agenda_files or { '~/org/**/*.org' },
    agenda = Config.org_agenda,
    default_notes_file = notes,
    todo_keywords = Config.org_todo_keywords
      or { 'TODO(t!) DOING(g!) BLOCKED(b@) | DONE(d!) CANCELLED(c@)' },
    log_done = 'time',
    log_into_drawer = 'LOGBOOK',
    ui = Config.org_ui or {
      indent_mode = true,
      bullets = { '◉', '○', '◈', '◇', '✳' },
    },
    capture = Config.org_capture or {
      templates = {
        n = { description = 'Note', template = '* %?\n  %U', target = notes },
        t = { description = 'Task', template = '* TODO %?\n  %U\n  %a', target = notes },
      },
    },
    mappings = Config.org_mappings or {
      -- Org-buffer commands (headings, links, tables, babel, ...) become
      -- buffer-local <LocalLeader> mappings instead of a global leader prefix.
      prefix = localleader,
      -- Global org actions live under <Leader>t (see plugin/20_keymaps.lua).
      global = {
        agenda = false,
        capture = false,
        store_link = false,
        goto_heading = false,
        clock_goto = false,
        clock_out = false,
        clock_cancel = false,
      },
      -- Keep the Emacs org-mode keys (C-c C-*, ...), but not org's global
      -- C-c a/c/l bindings (C-c l is our local-leader alias).
      emacs_global = false,
      org = {
        buffer_goto = localleader .. 'g',
        imenu = localleader .. 'G',
      },
    },
    links = vim.tbl_deep_extend('force', Config.org_links or {}, {
      types = { denote = denote.org_link_type() },
    }),
  })
  denote.setup()

  -- Open the agenda in a narrow right-side split (20% of the screen width).
  vim.api.nvim_create_autocmd('User', {
    pattern = 'OrgAgendaFinalize',
    callback = function() vim.cmd('vertical resize 20%') end,
  })
end)

-- Git interface ==============================================================

later(function()
  add({ 'https://github.com/NeogitOrg/neogit' })

  require('neogit').setup()
  vim.keymap.set('n', '<Leader>gg', '<Cmd>Neogit<CR>', { desc = 'Open Neogit' })
  vim.keymap.set('n', '<Leader>gs', '<Cmd>Neogit<CR>', { desc = 'Open Neogit status' })
end)

-- Debugging ==================================================================

-- Debug Adapter Protocol (DAP) support. Debug adapters are installed outside
-- Neovim: LLVM provides `lldb-dap` for Odin, Rust, and Zig, while Delve
-- provides `dlv` for Go. See README for the required commands.
now_if_args(function()
  add({
    'https://github.com/mfussenegger/nvim-dap',
    'https://github.com/theHamsta/nvim-dap-virtual-text',
    { src = 'https://github.com/igorlfs/nvim-dap-view', version = vim.version.range('1.*') },
  })

  local dap = require('dap')
  dap.adapters.lldb = {
    type = 'executable',
    command = 'lldb-dap',
    name = 'lldb',
  }
  dap.adapters.delve = {
    type = 'server',
    port = '${port}',
    executable = {
      command = 'dlv',
      args = { 'dap', '--listen', '127.0.0.1:${port}' },
      options = { detached = false },
    },
  }

  local lldb_launch = {
    name = 'Launch executable',
    type = 'lldb',
    request = 'launch',
    program = function()
      return vim.fn.input('Path to executable: ', vim.fn.getcwd() .. '/', 'file')
    end,
    cwd = '${workspaceFolder}',
    stopOnEntry = false,
    args = {},
  }
  dap.configurations.odin = { vim.deepcopy(lldb_launch) }
  dap.configurations.go = {
    {
      name = 'Launch package', type = 'delve', request = 'launch', mode = 'debug', program = '${file}',
    },
    {
      name = 'Debug test', type = 'delve', request = 'launch', mode = 'test', program = '${file}',
    },
  }
  dap.configurations.scala = {
    {
      name = 'Run or test file', type = 'scala', request = 'launch',
      metals = { runType = 'runOrTestFile' },
    },
    {
      name = 'Test target', type = 'scala', request = 'launch',
      metals = { runType = 'testTarget' },
    },
  }

  require('nvim-dap-virtual-text').setup({})
  require('dap-view').setup({})

  local map = function(mode, lhs, rhs, desc)
    vim.keymap.set(mode, '<LocalLeader>d' .. lhs, rhs, { desc = desc })
  end
  map('n', 'v', '<Cmd>DapViewToggle<CR>', 'Toggle debug view')
  map('n', 'b', dap.toggle_breakpoint, 'Toggle breakpoint')
  map('n', 'B', function()
    vim.ui.input({ prompt = 'Breakpoint condition: ' }, function(condition)
      if condition and condition ~= '' then dap.set_breakpoint(condition) end
    end)
  end, 'Set conditional breakpoint')
  map('n', 'c', dap.continue, 'Start or continue debugging')
  map('n', 'n', dap.step_over, 'Step over')
  map('n', 'i', dap.step_into, 'Step into')
  map('n', 'o', dap.step_out, 'Step out')
  map('n', 'r', dap.repl.open, 'Open debug REPL')
  map('n', 'w', '<Cmd>DapViewWatch<CR>', 'Watch expression at cursor')
  map('x', 'w', '<Cmd>DapViewWatch<CR>', 'Watch selected expression')
end)

-- Alternative files (source <-> test, etc.) ==================================

now_if_args(function()
  add({ 'https://github.com/rgroli/other.nvim' })

  local ok, other = pcall(require, 'other-nvim')
  if not ok then return end

  other.setup({
    mappings = { 'rails', 'golang', 'elixir' },
  })
end)

-- REPLs =====================================================================

-- iron.nvim provides interactive REPLs over terminal buffers. Its keymaps are
-- intentionally not installed globally: language ftplugins define buffer-local
-- <LocalLeader> mappings (see `after/ftplugin/ruby.lua` and `scala.lua`).
--
-- swank.nvim is a pure-Lua Swank client for Common Lisp. It attaches to Lisp
-- buffers with its own buffer-local keymaps; `leader` is set to <LocalLeader>
-- so they live under `,` like the other filetype-specific mappings.
now_if_args(function()
  add({
    'https://github.com/Vigemus/iron.nvim',
    'https://github.com/corigne/swank.nvim',
  })

  local ok_iron, iron = pcall(require, 'iron.core')
  if ok_iron then
    local view = require('iron.view')
    local common = require('iron.fts.common')
    local ruby_repl = require('ruby_repl')
    local scala_repl = require('scala_repl')

    iron.setup({
      config = {
        scratch_repl = true,
        -- Emacs shows inf-ruby in a 33% right side window.
        repl_open_cmd = view.split.vertical.botright('33%'),
        repl_definition = {
          ruby = {
            command = ruby_repl.console_command,
            format = common.bracketed_paste,
          },
          scala = {
            command = scala_repl.console_command,
            open = ':paste',
            close = '\04',
          },
        },
      },
      highlight = { italic = true },
      ignore_blank_lines = true,
    })
  end

  local ok_swank, swank = pcall(require, 'swank')
  if ok_swank then
    swank.setup({
      leader = '<LocalLeader>',
      autostart = { enabled = true, implementation = 'sbcl' },
      -- Match the Emacs sly-mrepl right side window.
      ui = { repl = { position = 'right', size = 0.33 } },
    })
  end
end)

-- Compile and test (Emacs compilation mode) =================================

-- Commands run asynchronously with output in the `*compilation*` buffer.
-- Output is parsed with 'errorformat' into the quickfix list (surfaced by
-- quicker.nvim). `<Leader>c` / `<Leader>C` (and `<Leader>pc` / `<Leader>pt`)
-- prompt for a command, prefilled with the last command for this directory or
-- the per-filetype default below; edit it to run any shell command.
-- Per-filetype defaults can be extended in `custom.lua`.
Config.compile_cmds = vim.tbl_deep_extend('keep', Config.compile_cmds or {}, {
  go = { cmd = 'go build ./...', efm = '%f:%l:%c: %m' },
})

Config.test_cmds = vim.tbl_deep_extend('keep', Config.test_cmds or {}, {
  go = { cmd = 'go test ./...', efm = '%f:%l:%c: %m' },
  ruby = { cmd = 'bundle exec rspec', efm = '%f:%l: %m,%*[^[] [%f:%l]: %m' },
  scala = { cmd = 'sbt test', efm = '%f:%l: %m' },
  sbt = { cmd = 'sbt test', efm = '%f:%l: %m' },
})

local compilation = require('compilation')
compilation.setup({
  compile_cmds = Config.compile_cmds,
  test_cmds = Config.test_cmds,
})

Config.compile = function() compilation.compile() end
Config.test = function() compilation.test() end
Config.recompile = function() compilation.recompile() end

vim.keymap.set('n', '<Leader>c', Config.compile, { desc = 'Compile (prompt, arbitrary command)' })
vim.keymap.set('n', '<Leader>C', Config.test, { desc = 'Run tests (prompt, arbitrary command)' })
vim.keymap.set('n', '<Leader>pc', Config.compile, { desc = 'Project compile' })
vim.keymap.set('n', '<Leader>pt', Config.test, { desc = 'Project test' })
vim.keymap.set('n', '<Leader>pr', Config.recompile, { desc = 'Recompile last command' })
vim.keymap.set('n', '<Leader>pk', function() compilation.kill() end, { desc = 'Kill compilation' })
vim.keymap.set('n', '<Leader>po', function() compilation.toggle() end, { desc = 'Toggle compilation buffer' })

-- Run qfl on steroids =======================================================

later(function()
  add({ 'https://github.com/stevearc/quicker.nvim' })

  require('quicker').setup()
  vim.keymap.set('n', '<Leader>q', function() require('quicker').toggle() end, { desc = 'Toggle quickfix' })
  vim.keymap.set('n', '<A-n>', '<Cmd>cnext<CR>', { desc = 'Next quickfix item' })
  vim.keymap.set('n', '<A-p>', '<Cmd>cprevious<CR>', { desc = 'Previous quickfix item' })
end)

-- Statusline =================================================================

later(function()
  add({ 'https://github.com/nvim-lualine/lualine.nvim' })

  require('lualine').setup({
    options = {
      theme = 'auto',
      component_separators = { left = ' ', right = ' ' },
      section_separators = { left = '', right = '' },
    },
    sections = {
      lualine_a = { 'mode' },
      lualine_b = { 'branch', 'diff', 'diagnostics' },
      lualine_c = { 'filename' },
      lualine_x = { 'filetype' },
      lualine_y = { 'progress' },
      lualine_z = { 'location' },
    },
  })
end)

-- Multiple cursors ===========================================================
-- Neovim 0.13 ships native multicursor support (see :h multicursor). Defaults:
--   Q          toggle a cursor at the current position
--   zq{motion} place cursors at motion targets (zqw words, zqgn matches)
--   q=         toggle follow mode
--   gQ         restore previous cursors
--   ]C / [C    next / previous cursor
--   CTRL-L     clear all cursors
--   g<C-a>     insert ascending counter at each cursor

-- Tree-sitter ================================================================

-- Tree-sitter is a tool for fast incremental parsing. It converts text into
-- a hierarchical structure (called tree) that can be used to implement advanced
-- and/or more precise actions: syntax highlighting, textobjects, indent, etc.
--
-- Tree-sitter support is built into Neovim (see `:h treesitter`). However, it
-- requires two extra pieces that don't come with Neovim directly:
-- - Language parsers: programs that convert text into trees. Some are built-in
--   (like for Lua), 'nvim-treesitter' provides many others.
--   NOTE: It requires third party software to build and install parsers.
--   See the link for more info in "Requirements" section of the MiniMax README.
-- - Query files: definitions of how to extract information from trees in
--   a useful manner (see `:h treesitter-query`). 'nvim-treesitter' also provides
--   these, while 'nvim-treesitter-textobjects' provides the ones for Neovim
--   textobjects (see `:h text-objects`, `:h MiniAi.gen_spec.treesitter()`).
--
-- Add these plugins now if file (and not 'mini.starter') is shown after startup.
--
-- Troubleshooting:
-- - Run `:checkhealth vim.treesitter nvim-treesitter` to see potential issues.
-- - In case of errors related to queries for Neovim bundled parsers (like `lua`,
--   `vimdoc`, `markdown`, etc.), manually install them via 'nvim-treesitter'
--   with `:TSInstall <language>`. Be sure to have necessary system dependencies
--   (see MiniMax README section for software requirements).
now_if_args(function()
  -- Define hook to update tree-sitter parsers after plugin is updated
  local ts_update = function() vim.cmd('TSUpdate') end
  Config.on_packchanged('nvim-treesitter', { 'update' }, ts_update, ':TSUpdate')

  add({
    'https://github.com/nvim-treesitter/nvim-treesitter',
    'https://github.com/nvim-treesitter/nvim-treesitter-textobjects',
  })

  -- Define languages which will have parsers installed and auto enabled
  -- After changing this, restart Neovim once to install necessary parsers. Wait
  -- for the installation to finish before opening a file for added language(s).
  Config.treesitter_languages = {
    'lua',
    'vimdoc',
    'markdown',
    'markdown_inline',
    'ada',
    'bash',
    'commonlisp',
    'css',
    'elixir',
    'go',
    'gotmpl',
    'helm',
    'html',
    'ini',
    'json',
    'lillith',
    'odin',
    'ruby',
    'scala',
    'toml',
    'yaml',
  }
  local isnt_installed = function(lang)
    return #vim.api.nvim_get_runtime_file('parser/' .. lang .. '.*', false) == 0
  end
  local to_install = vim.tbl_filter(isnt_installed, Config.treesitter_languages)
  if #to_install > 0 then require('nvim-treesitter').install(to_install) end

  -- Enable tree-sitter after opening a file for a target language
  local filetypes = {}
  for _, lang in ipairs(Config.treesitter_languages) do
    for _, ft in ipairs(vim.treesitter.language.get_filetypes(lang)) do
      table.insert(filetypes, ft)
    end
  end
  Config.start_treesitter = function(bufnr)
    local ok = pcall(vim.treesitter.start, bufnr)
    return ok
  end
  local ts_start = function(ev) Config.start_treesitter(ev.buf) end
  Config.new_autocmd('FileType', filetypes, ts_start, 'Start tree-sitter')
end)

-- Language servers ===========================================================

-- Language Server Protocol (LSP) is a set of conventions that power creation of
-- language specific tools. It requires two parts:
-- - Server - program that performs language specific computations.
-- - Client - program that asks server for computations and shows results.
--
-- Here Neovim itself is a client (see `:h vim.lsp`). Language servers need to
-- be installed separately based on your OS, CLI tools, and preferences.
-- See note about 'mason.nvim' at the bottom of the file.
--
-- Neovim's team collects commonly used configurations for most language servers
-- inside 'neovim/nvim-lspconfig' plugin.
--
-- Add it now if file (and not 'mini.starter') is shown after startup.
--
-- Troubleshooting:
-- - Run `:checkhealth vim.lsp` to see potential issues.
now_if_args(function()
  add({
    'https://github.com/neovim/nvim-lspconfig',
    'https://github.com/b0o/SchemaStore.nvim',
    'https://github.com/scalameta/nvim-metals',
  })

  -- Use `:h vim.lsp.enable()` to automatically enable language server based on
  -- the rules provided by 'nvim-lspconfig'.
  -- Use `:h vim.lsp.config()` or 'after/lsp/' directory to configure servers.
end)

-- Formatting =================================================================

-- Programs dedicated to text formatting (a.k.a. formatters) are very useful.
-- Neovim has built-in tools for text formatting (see `:h gq` and `:h 'formatprg'`).
-- They can be used to configure external programs, but it might become tedious.
--
-- The 'stevearc/conform.nvim' plugin is a good and maintained solution for easier
-- formatting setup.
later(function()
  add({ 'https://github.com/stevearc/conform.nvim' })

  -- See also:
  -- - `:h Conform`
  -- - `:h conform-options`
  -- - `:h conform-formatters`
  require('conform').setup({
    default_format_opts = {
      -- Allow formatting from LSP server if no dedicated formatter is available
      lsp_format = 'fallback',
    },
    -- Map of filetype to formatters
    -- Make sure that necessary CLI tool is available
    -- formatters_by_ft = { lua = { 'stylua' } },
  })
end)

-- Snippets ===================================================================

-- Although 'mini.snippets' provides functionality to manage snippet files, it
-- deliberately doesn't come with those.
--
-- The 'rafamadriz/friendly-snippets' is currently the largest collection of
-- snippet files. They are organized in 'snippets/' directory (mostly) per language.
-- 'mini.snippets' is designed to work with it as seamlessly as possible.
-- See `:h MiniSnippets.gen_loader.from_lang()`.
later(function() add({ 'https://github.com/rafamadriz/friendly-snippets' }) end)

-- Honorable mentions =========================================================

-- 'mason-org/mason.nvim' (a.k.a. "Mason") is a great tool (package manager) for
-- installing external language servers, formatters, and linters. It provides
-- a unified interface for installing, updating, and deleting such programs.
--
-- The caveat is that these programs will be set up to be mostly used inside Neovim.
-- If you need them to work elsewhere, consider using other package managers.
--
-- You can use it like so:
-- now_if_args(function()
--   add({ 'https://github.com/mason-org/mason.nvim' })
--   require('mason').setup()
-- end)

-- Beautiful, usable, well maintained color schemes outside of 'mini.nvim' and
-- have full support of its highlight groups. Use if you don't like 'miniwinter'
-- enabled in 'plugin/30_mini.lua' or other suggested 'mini.hues' based ones.
-- Config.now(function()
--  -- Install only those that you need
--  add({
--    'https://github.com/sainnhe/everforest',
--    'https://github.com/Shatur/neovim-ayu',
--    'https://github.com/ellisonleao/gruvbox.nvim',
--  })
--
--   -- Enable only one
--   vim.cmd('color everforest')
-- end)
