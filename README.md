# Neovim

MiniMax-based Neovim 0.13 configuration. Built on the mini.nvim ecosystem,
with Org mode, a system-following Modus theme, and Emacs-style compile/test.

## Requirements

Neovim 0.13+, Git, network access for the first plugin clone, and a C compiler
for Tree-sitter parsers. Language servers, debug adapters, and compilers are
installed separately (see the language table below).

## Install

Clone this directory to `~/.config/nvim`, then start `nvim` once and wait for
plugin and Tree-sitter installation to finish. Restart Neovim. Plugin revisions
are tracked in `nvim-pack-lock.json`.

## Update and rollback

- Update plugins: `:lua vim.pack.update()` (review and commit the lockfile).
- Rollback: restore a known-good `nvim-pack-lock.json`, restart, then run
  `:lua vim.pack.update(nil, { offline = true, target = 'lockfile' })`.
- After install/update run `:checkhealth`, `:checkhealth vim.lsp`,
  `:checkhealth vim.treesitter`, and `:checkhealth org`.

## Theme

The theme follows the OS color scheme on macOS and Linux: Modus Operandi
(tinted) in light mode, Modus Vivendi in dark mode. It reads the system
preference at startup and re-applies when `background` changes. The cursor is
kept high-contrast on both backgrounds.

Force a fixed mode in `custom.lua`: `vim.o.background = 'light'` (or `'dark'`).

## Neovide (GUI)

`plugin/50_neovide.lua` configures the Neovide GUI frontend and is a no-op
inside a terminal. It turns off every cursor animation (travel, typing lag,
trail, particles), makes splits/windows appear instantly, and keeps scroll
animation short (0.1s) so long jumps stay followable. Zoom with `<C-=>` /
`<C-->` / `<C-0>`.

The font, window frame, and other application settings are **not** here: they
live in Neovide's own `~/.config/neovide/config.toml` (Maple Mono NF, size 14),
which is managed by the `boxconfig` repository. Do not set `guifont` in this
config: an explicitly set `guifont` overrides that file.

## Personalization

Copy `custom.lua.example` to `custom.lua` (gitignored) and edit it. It is
sourced before the numbered `plugin/*.lua` files, so settings set there
(org paths, compile/test commands, TODO keywords, theme) take effect.

## Daily keys

`<Space>` is the leader and `,` the local leader.

| Key | Action |
| --- | --- |
| `<Space>f` / `<Space>F` | Files at root / current directory |
| `<Space>e` / `<Space>.` / `-` | Oil root / file directory / parent directory |
| `<Space>b` / `<Space>gc` / `<Space>J` | Buffers / changed files / jumplist |
| `<Space>s` | Toggle Aerial outline |
| `<Space>d` / `<Space>D` | Document / workspace diagnostics |
| `<Space>c` | Toggle line comment |
| `<Space>a` / `<Space>r` / `<Space>h` / `<Space>k` | Code action / rename / references / hover |
| `<Space>S` | Workspace symbols |
| `<Space>x` | Clipboard prefix (`p`/`P` paste after/before, `y`/`Y` yank, `R` replace) |
| `<Space>p` | Project prefix (`p` switch, `b` back, `a` add current, `m` manual add, `s` scan, `r` prune) |
| `<Space>/` / `<Space>?` / `<Space>*` | Ripgrep in project / commands / grep word |
| `<Space>\|` | Vertical split |
| `<Space>w` | Window prefix |
| `<Space>gg` | Neogit |
| `<Space>q` | Toggle quickfix (quicker) |
| `<Space>la` / `<Space>lt` / `<Space>lv` | Alternative file / its test / in vsplit |
| `<Space>ll` | Web bookmarks |
| `<Space>gr` / `<Space>gp` / `<Space>gP` / `<Space>gi` | Git: open repo / branch PR / project PRs / PR status |
| `<Space>,` | PMD prefix (`<Space>,,` projects, `t` teams, `p` people, `s` service groups, `a` AMQP, `c` cache clear) |
| `<Space>mc` / `<Space>mt` / `<Space>mr` | Compile / test / recompile (arbitrary command prompt) |
| `<Space>mk` / `<Space>mo` | Kill compilation / toggle compilation buffer |
| `<Space>o` | Org prefix (agenda, capture, ...) |
| `<Space>tt` / `<Space>tx` / `<Space>te` | Agenda / capture task / open tasks file |
| `<Space>jj` / `<Space>jJ` / `<Space>je` / `<Space>jf` / `<Space>j/` | Jot note / scratch / notes dir / find note / ripgrep notes |
| `<,>d` | Debug prefix |

Surrounding uses mini.surround's standard `s` grammar (`saiw)`, `sdf`, `srb[`,
`shf`). Textobjects use mini.ai: `diF`, `caC`, `vib`. mini.clue lists the
available keys after `<Space>`, `s`, `a`, `i`, and other triggers.

## Multiple cursors (native, Neovim 0.13)

| Key | Action |
| --- | --- |
| `Q` | Toggle a cursor at the current position |
| `zq{motion}` | Cursors at motion targets (`zqw` words, `zqgn` matches) |
| `q=` | Toggle follow mode |
| `gQ` | Restore previous cursors |
| `]C` / `[C` | Next / previous cursor |
| `<C-l>` | Clear all cursors |
| `g<C-a>` | Insert ascending counter at each cursor |

See `:h multicursor`.

## Org mode

Notes and tasks use org.nvim (xheisenbugx/org.nvim). Org commands live under
`<Space>o` (agenda `<Space>oa`, capture `<Space>oc`, ...); quick task/note
shortcuts mirror the Emacs leader: `<Space>tt` agenda, `<Space>tx` capture task,
`<Space>te` open tasks, `<Space>jj` jot note, `<Space>je` notes dir,
`<Space>jf` find note, `<Space>j/` ripgrep notes. Press `g?` in an org buffer to
list all keys. Set `org_directory`, `agenda_files`, `default_notes_file`, TODO
keywords, and capture templates in `custom.lua`.

## Compile and test

This is an Emacs compilation-mode-style command runner (`lua/compilation.lua`):

- `<Space>mc` (`:Compile`) prompts for a shell command; press `<CR>` to use the
  prefilled default or edit it to run any command. `:Compile <cmd>` runs a
  command directly without prompting.
- `<Space>mt` (`:Test`) does the same with test-command defaults.
- `<Space>mr` (`:Recompile`, or `:Recompile!` to edit) repeats the last command.
- `<Space>mk` kills the running job; `<Space>mo` toggles `*compilation*`.
- In `*compilation*`: `q` closes, `r` recompiles, `k` kills, `<CR>` jumps to the
  error under the cursor.

Commands run asynchronously in the project directory. Output streams to
`*compilation*`, and on exit it is parsed with `errorformat` into the quickfix
list (surfaced by quicker.nvim; `<A-n>`/`<A-p>` navigate errors). The last
command is remembered per directory, and command history is available while
prompting (`<C-p>`/`<Up>`). Defaults cover Go, Ruby, and Scala; add more in
`custom.lua` via `Config.compile_cmds` / `Config.test_cmds`.

## Projects

Project switching uses `cd-project.nvim` (`plugin/34_project.lua`), with the
project database in `stdpath('state') .. '/cd-project.nvim.json'`. The picker
uses `vim.ui.select`, so it is presented by MiniPick.

- `<Space>pp` / `:CdProject` — select a project and change directory. The
  current project is registered automatically on startup.
- `<Space>pb` / `:CdProjectBack` — switch back to the previous project.
- `<Space>pa` / `:CdProjectAdd` — add the current project.
- `<Space>pm` / `:CdProjectManualAdd` — add a project by path.
- `<Space>ps` / `:CdProjectScan` — scan the current directory for git repos.
- `<Space>pr` / `:CdProjectPrune` — remove projects whose directories are gone.

Clipboard actions live under `<Space>x` (`+Clipboard`): `<Space>xp`/`<Space>xP`
paste after/before, `<Space>xy`/`<Space>xY` yank, and `<Space>xR` replaces the
selection with the clipboard.

## Web links

Port of `links.el` (`lua/links.lua`):

Git-related actions live under the `<Space>g` (`+Git`) prefix:

- `<Space>ll` / `:LinksBookmarks` — select and open a configured web bookmark
  (`Config.quick_links`), with a URL preview.
- `<Space>gc` — changed files (`git_files scope="modified"`).
- `<Space>gg` — Neogit.
- `<Space>gr` / `:LinksProjectRepository` — open the project's `origin` remote
  in the browser.
- `<Space>gP` / `:LinksProjectPullRequests` — select an open GitHub PR (with a
  preview showing branch and URL) and open it.
- `<Space>gp` / `:LinksCurrentBranchPullRequest` — open the current branch PR,
  or fall back to `gh pr create --web`.
- `<Space>gi` / `:LinksCurrentBranchPullRequestInfo` — show `*Current PR*` with
  state, review, CI check summary, and individual checks.

Candidates are selected through MiniPick. Configure bookmarks in `custom.lua`
as `Config.quick_links = { { 'Description', 'https://...' }, ... }`.

## PMD project metadata

Port of `consult-pmd.el` (`lua/consult_pmd.lua`), selected through MiniPick with
detail previews while browsing candidates:

- `<Space>,,` / `:PMDProjects` — projects (annotated with team, service type,
  org unit, lifecycle, head, contacts, and tags).
- `<Space>,t` / `:PMDTeams` — teams.
- `<Space>,p` / `:PMDPeople` — people.
- `<Space>,s` / `:PMDServiceGroups` — service groups.
- `<Space>,a` / `:PMDAMQPCatalog` — AMQP namespaces from the JSON catalog.
- `<Space>,c` / `:PMDCacheClear` — clear the entity and catalog caches.

`.PMD...!` commands force a cache refresh. Selecting an entity opens a
read-only detail buffer with grouped properties and action bindings (open/copy
repository URLs, open Teams/Confluence/docs, clone, search/browse GitHub, copy
emails, and so on). Set `Config.pmd_base_url` (defaults to
`https://project-metadata.nwse.io`) and provide the API key via
`Config.pmd_api_key`, `PMD_API_KEY`, or an auth-source entry (`~/.authinfo`,
`~/.authinfo.gpg`, `~/.netrc`, or pass) for the base URL host with login
`pmd-api-key`. Entity data is cached for `Config.pmd_cache_duration` seconds.

## Language servers

Install server executables independently. Project-local executables win where
supported.

| Language | Executable | Notes |
| --- | --- | --- |
| Lua | `lua-language-server` | Managed by mise (`mise.toml`). |
| Ruby | `ruby-lsp` | Detects `rubyfmt`/`standardrb` when the project supplies them; add the `ruby-lsp-rails` gem for Rails. |
| Go | `gopls` | Standalone `*.gotmpl` uses `gotmpl`; in-chart templates use `helm`. |
| Helm | `helm_ls` | Rooted at an ancestor `Chart.yaml`. |
| YAML | `yaml-language-server` | Plain YAML only. |
| JSON | `vscode-json-language-server` | From `vscode-langservers-extracted`. |
| HTML | `vscode-html-language-server` | |
| CSS | `vscode-css-language-server` | From `vscode-langservers-extracted`. |
| Bash | `bash-language-server` | |
| Elixir | `expert` | `mise use expert` or `brew install expert`. |
| Odin | `ols` | Keep `odin` on PATH; optional `ols.json`. |
| Scala | `metals` | Requires Java and an sbt/Mill/Scala CLI workspace. |
| Ada | `ada_language_server`, GNAT | Managed per project by mise. |
| Markdown | `simple-completion-language-server` | Optional word completion. |
| Org | org.nvim (in-process) | No external server; `:checkhealth org`. |

## Debugging

Install debug adapters separately: LLVM `lldb-dap` (Odin), Delve `dlv` (Go),
and Metals' DAP (Scala). `<,>d` prefixes the debug mappings (`v` view, `b`/`B`
breakpoints, `c` continue, `n`/`i`/`o` step, `r` REPL, `w` watch).

## Troubleshooting

- First start needs network. A failed clone: restore connectivity, delete the
  affected package, restart.
- Missing LSP: `:checkhealth vim.lsp`, then `:echo executable('gopls')`.
- Ruby shim error: pin a Ruby and `ruby-lsp` in mise, or use the project's
  Bundler. `ruby-lsp --version` must succeed.
- Wrong Helm behavior: confirm an ancestor `Chart.yaml`; check `:set filetype?`.
- Tree-sitter error: `:checkhealth vim.treesitter nvim-treesitter`, then
  `:TSInstall <language>`.
- Oil change not applied: use `:write`; changes require save and confirmation.
