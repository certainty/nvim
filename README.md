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
live in Neovide's own `~/.config/neovide/config.toml` (Maple Mono NF, size 11),
which is managed by the `boxconfig` repository. Do not set `guifont` in this
config: an explicitly set `guifont` overrides that file.

## Personalization

Copy `custom.lua.example` to `custom.lua` (gitignored) and edit it. It is
sourced before the numbered `plugin/*.lua` files, so settings set there
(org paths, compile/test commands, TODO keywords, theme) take effect.

## Daily keys

`<Space>` is the leader and `,` the local leader.

The leader prefix structure follows the Emacs `my/leader-map`:

| Key | Action |
| --- | --- |
| `<Space>f` / `<Space>F` | Project files / find file by path |
| `<Space>.` / `<Space>e` / `<Space>-` | Oil file dir / project root / parent (extra) |
| `<Space>b` / `<Space>B` | Project buffers / all buffers |
| `<Space>/` / `<Space>?` | Ripgrep project / command picker (extra) |
| `<Space>c` / `<Space>C` | Compile / test prompt (`C` is an extra; tests are language-specific in Emacs) |
| `<Space>n` | Notes prefix (`nn` new Denote note, `nl` insert link, `nb` backlinks, `nr` rename, `nj` capture, `nJ` inbox, `ne` dir, `nf` find, `n/` grep, `n.` store link) |
| `<Space>X` | Capture note |
| `<Space>o` | Open prefix (`o.` file at point, `ot` project terminal toggle, `ol` bookmarks, `oo` recent files, `of` current-dir files extra) |
| `<Space>p` | Project prefix (`p` switch, `b` back, `a` add, `m` manual, `s` scan, `x` prune, `d` Oil root, `c` compile, `t` test, `r` recompile, `k` kill, `o` output, `R` revert) |
| `<Space>x` | Editing prefix (`c` comment, `p`/`P`/`y`/`Y`/`R` clipboard extras, `<`/`>` shift, `=` indent) |
| `<Space>s` | Search prefix (`/` ripgrep, `g` git grep, `i` document symbols, `I` workspace symbols, `m` Aerial outline, `*` grep word) |
| `<Space>g` | Git prefix (`gg`/`gs` Neogit, `c` changed files extra, `r`/`p`/`P`/`i` repo/PR links) |
| `<Space>t` | Tasks/org prefix (`tt` overview, `ta` agenda, `tT` dispatcher, `tc`/`tx` capture, `tg` goto heading, `tl` store link, `te` tasks file, `tk g/o/q` clocks) |
| `<Space>d` | Diagnostics prefix (`dn`/`dp` next/prev, `dl` project list, `df` document list) |
| `<Space>w` | Window prefix (`ww` next, `wv`/`ws` split, `wh/j/k/l` focus, `wq`/`wo` close/only, `wH/J/K/L` move; extra). Window navigation also works with built-in `<C-w>hjkl`; `<C-hjkl>` is not bound (so `<C-l>` stays multicursor clear) |
| `<Space>,` | PMD prefix (`<Space>,,` projects, `t` teams, `p` people, `s` service groups, `a` AMQP, `c` cache clear) |
| `<Space>l` / `<C-c>l` / `,` | LocalLeader aliases and prefix for filetype-local mappings |
| `<Space>z` / `<Space>=` | Repeat last change / indent function (treesitter `=aF`) |
| `<Space>\|` | Vertical split |
| `<Space>q` | Toggle quickfix (quicker, extra) |
| `<Space>gg` / `<Space>gs` | Neogit |
| `<,>d` | Debug prefix |
| `<,>x` / `<,>n` / `<,>f` / `<,>F` / `<,>h` / `<,>R` / `<,>S` | LSP (LSP buffers only): code action / rename / format / format selection / hover / references / workspace symbols |
| `<,>e` / `<,>r` | Filetype-local send / REPL prefixes (Ruby, Scala, Common Lisp) |
| `<,>a` / `<,>t` | Ruby/Scala/Go alternate file; current test file/target/package (RSpec/Minitest, sbt, Go) |
| `<,>b` / `<,>T` / `<,>r` | Go (Go buffers only): build package / test under cursor / run main package |

See **Leader map deviations** below for the places where Neovim cannot or does
not match the Emacs prefixes exactly.

In terminal/REPL buffers, `<C-Esc>` exits terminal mode to Normal mode (mapped
to `<C-\><C-n>`); `<Esc>` stays available to programs running in the terminal,
and `<C-\><C-o>` runs one Normal-mode command before returning to Terminal mode.
In terminal emulators that don't distinguish Ctrl+Esc from Esc, use the built-in
`<C-\><C-n>`.

Surrounding uses mini.surround's standard `s` grammar (`saiw)`, `sdf`, `srb[`,
`shf`). Textobjects use mini.ai: `diF`, `caC`, `vib`. mini.clue lists the
available keys after `<Space>`, `s`, `a`, `i`, and other triggers.

In Visual mode, `v` expands the selection to the next outer tree-sitter node
and `V` shrinks to the inner/child node (expand-region style; falls back to
LSP selection ranges). Repeat `v`/`V` to grow/shrink. Neovim 0.13's built-in
incremental selections also work: `an` expands to parent node, `in` shrinks to
child, `]n`/`[n` select next/previous node, and `]N`/`[N` grow to
next/previous sibling.

### Leader map deviations

- The leader trigger is still `<Space>` and local leader is `,`; Emacs uses
  `C-j` with `SPC l`/`C-c l` aliases. `<Space>l` and `<C-c>l` are mapped to the
  local leader so both finger habits work.
- `org.nvim` normally occupies `<Space>o`; instead, its org-buffer commands are
  buffer-local under `<LocalLeader>` (``,``), and its global actions are folded
  into `<Space>t` (tasks). Its global `C-c a`/`C-c c`/`C-c l` shortcuts are
  disabled so `C-c l` remains the local-leader alias.
- The Emacs `m` (mise) prefix is intentionally omitted, per request.
- Emacs notes include project-note capture/open/select (`p j`, `p J`,
  `p C-j`); project notes are not ported. `<Space>np` remains an alias to the
  project prefix. Denote-style notes are supported natively (see **Denote
  notes** below).
- Emacs editing-prefix features without a direct Neovim equivalent are not
  bound: subword motion (`x f`/`x b`), `embrace` (`x e`), change-inner/outer
  (`x i`/`x o`), iedit (`x m m`/`x m d`), substitute-in-defun/buffer
  (`x s`/`x S`). Neovim uses `mini.surround`, `mini.ai`, and native multicursor
  (`Q`, `zq{motion}`, etc.) instead. Clipboard mappings are extras under
  `<Space>x`.
- Window-prefix `wt` (layout transpose) and `wu`/`wU` (winner undo/redo) have no
  Neovim equivalent; the extra split/focus/move mappings above are kept.
- `<Space>D` (Docker) is unbound because no Docker integration is installed.
- `<Space>F` is a path prompt (Neovim `find-file` equivalent), and Oil replaces
  Dired for `.`/`e`/`-` and `p d`.
- Compile matches Emacs `<Space>c`; `<Space>C`, `<Space>p t`, `<Space>p r`,
  `<Space>p k`, and `<Space>p o` are Neovim extras. Emacs RSpec/Minitest and
  Scala test helpers live outside the leader; in Neovim Scala's `<,>t` is
  ported, and `<Space>C`/`<Space>p t` prompt with the per-filetype test command.
- `<Space>q`, `<Space>?`, `<Space>-`, `<Space>gc`, and `<Space>o f` are small
  Neovim extras. `<Space>o t` mirrors Emacs `vterm-toggle` using Neovim's
  built-in terminal: it opens the current project's terminal in a 33% right
  side split (with the shell starting in the project root) and toggles it
  hidden/visible without killing the job. Each project keeps its own terminal.
- LSP keeps standard buffer-local Vim keys (`gd`, `gD`, `gT`, `gi`, `gr`, `K`,
  `gK`) alongside the Emacs-style localleader actions (`x`, `n`, `f`, `F`, `h`)
  and adds `<,>R` references and `<,>S` workspace symbols.
- `<Space>s i` uses the LSP document-symbol picker (`consult-imenu`);
  `<Space>s I` uses the LSP workspace-symbol picker (`consult-imenu-multi`);
  `<Space>s m` toggles the Aerial outline panel.
- `<Space>s *` / `<Space>s g` use MiniPick ripgrep/git-grep; `<Space>o o` uses
  MiniPick `oldfiles` for recent files; `<Space>o .` uses `gf`-style file under
  cursor plus `vim.ui.open` for URLs.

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

## Writing

Markdown, Org, and plain text buffers get buffer-local writing helpers under
`<LocalLeader>` (`<Space>`/`<C-c>` also alias to local leader in Normal mode):

| Key | Action |
| --- | --- |
| `<LocalLeader>ww` | Toggle distraction-free writing mode: hides numbers, sign/fold column, list chars and color column; enables wrap and spell check; disables completion (blink.cmp and built-in sources) |
| `<LocalLeader>ws` | Toggle spell checking in the current window |
| `<LocalLeader>wg` | Toggle Harper grammar checking for the current buffer |

Markdown buffers still enable spell check and wrap by default; Org and text
buffers start without spell check. Spell language defaults to `en_us` and can be
changed with `Config.spelllang`. Grammar checking uses `harper-ls` on demand;
install it with `mise use -g harper-ls` (the helper reports if it is missing).

## Org mode

Notes and tasks use org.nvim (xheisenbugx/org.nvim). In org buffers its
headings/subtrees, links, tables, babel, clock/effort, refile/export, etc. are
buffer-local under `<LocalLeader>` (``,``) rather than a global leader prefix.
For example `,g` goes to a heading in the buffer (`org-goto`), `,G` opens the
headline imenu location list, `,i*` inserts headings/elements, `,h*` operates
on headings/subtrees, `,l*` handles links, `,T*` tables, `,b*` babel, and
`,x*` clock/effort/preview. Press `,` (mini.clue) or `g?` in an org buffer to
see the available keys.

Global org actions live under `<Space>t`: `<Space>tt` task overview,
`<Space>ta` agenda week/day, `<Space>tT` agenda dispatcher, `<Space>tx`
capture task, `<Space>tc` capture with template prompt, `<Space>tg` go to
heading in agenda files, `<Space>tl` store link, `<Space>te` open tasks,
`<Space>tk g/o/q` go to clocked task / clock out / cancel clock. Notes
shortcuts mirror the Emacs leader: `<Space>nj` / `<Space>X` capture note,
`<Space>nJ` open notes inbox, `<Space>ne` notes dir, `<Space>nf` find note,
`<Space>n/` ripgrep notes, `<Space>n.` store link. Set `org_directory`,
`agenda_files`, `default_notes_file`, TODO keywords, and capture templates in
`custom.lua`.

## Denote notes

`lua/denote.lua` implements the Denote file-naming scheme without another
plugin:

`YYYYMMDDTHHMMSS--title__keyword1_keyword2.org`

Notes live in `Config.denote_directory` (defaults to `Config.notes_directory`).
- `<Space>nn` (`:DenoteNew`) prompts for title/keywords in the notes directory
  and creates a note with Org front matter (`#+title`, `#+date`,
  `#+filetags`, `#+identifier`, plus `#+signature` when a signature is
  present). Keywords complete with Tab from keywords inferred from existing
  notes plus `Config.denote_known_keywords` (defaults to Denote's
  `emacs/philosophy/politics/economics`); set `Config.denote_infer_keywords =
  false` to use only the known list.
- `<Space>nl` (`:DenoteLink`) picks a note with MiniPick and inserts
  `[[denote:ID][Title]]` at the cursor.
- `<Space>nr` (`:DenoteRename`) renames the current note while preserving its
  identifier, so existing links stay valid.
- `<Space>nb` (`:DenoteBacklinks`) opens a MiniPick list of every note linking
  to the current note's identifier; preview shows surrounding lines, and
  selecting an entry jumps to the linking line.
- `org.nvim` has a custom `denote:` link type: `<CR>`/`gx` follows it by
  identifier (including `denote:ID::*Heading` context links), and `,li`
  (`org-insert-link`) completes note identifiers via MiniPick.
- Storing a link from a Denote note (`<Space>n.` / `,ls` / `org-store-link`)
  stores `denote:ID` plus the note description (signature and title), matching
  Emacs Denote's `org-store-link` integration. Set
  `Config.denote_org_store_link_to_heading = 'context'` (or `'id'`) to include
  the current Org heading in stored links; default is file-level links like
  Emacs.
- Note discovery and identifier resolution are recursive under the notes
  directory, so notes in subdirectories work too.
- `<Space>nf` and `<Space>n/` continue to find/grep files in the notes
  directory.

`cvigilv/denote.nvim` is also available and has rename/backlinks support, but
its org integration targets `nvim-orgmode` and sets `ft=org.denote`, which
prevents `org.nvim` from attaching; it also expects Telescope for link search.

## Compile and test

This is an Emacs compilation-mode-style command runner (`lua/compilation.lua`):

- `<Space>c` / `<Space>p c` (`:Compile`) prompts for a shell command; press
  `<CR>` to use the prefilled default or edit it to run any command.
  `:Compile <cmd>` runs a command directly without prompting.
- `<Space>C` / `<Space>p t` (`:Test`) does the same with test-command defaults
  (`C` and `p t` are Neovim extras; Emacs tests are mode-specific).
- `<Space>p r` (`:Recompile`, or `:Recompile!` to edit) repeats the last command.
- `<Space>p k` kills the running job; `<Space>p o` toggles `*compilation*`.
- In `*compilation*`: `q` closes, `r` or `g` reruns the last command, `k` kills,
  `<CR>` jumps to the error under the cursor.

Commands run asynchronously in the project directory. Output streams to
`*compilation*`, and on exit it is parsed with `errorformat` into the quickfix
list (surfaced by quicker.nvim; `<A-n>`/`<A-p>` navigate errors). The last
command is remembered per directory, and command history is available while
prompting (`<C-p>`/`<Up>`). Defaults cover Go, Ruby, and Scala; add more in
`custom.lua` via `Config.compile_cmds` / `Config.test_cmds`. In Go buffers the
local leader adds `<,>b` (build current package), `<,>t` (run package tests),
`<,>T` (run the test/benchmark/example under the cursor), `<,>r` (run the
current main package), and `<,>a` (alternate source/test file). `go build`
for `<,>b` uses `-o /dev/null` so it checks compilation without leaving a
binary in the tree.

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
- `<Space>px` / `:CdProjectPrune` — remove projects whose directories are gone.
- `<Space>pd` — project root in Oil (matches Emacs `project-dired`).
- `<Space>ot` — toggle the project terminal in a right-side split, starting in
  the project root (matches Emacs `vterm-toggle` project scope).
- `<Space>pR` — reload changed project buffers (`:checktime`).
- `<Space>p c` / `<Space>p t` / `<Space>p r` / `<Space>p k` / `<Space>p o` —
  compile / test / recompile / kill / toggle compilation (see above).

Clipboard actions are extras under `<Space>x` (`+Clipboard`): `<Space>xp`/
`<Space>xP` paste after/before, `<Space>xy`/`<Space>xY` yank, and `<Space>xR`
replaces the selection with the clipboard.

## Mise

When switching projects (`:CdProject`) or changing directory, `lua/mise.lua`
runs `mise hook-env` for the new directory and applies exported/unset variables
to `vim.env`. This keeps project toolchains available without relying on the
shell prompt hook. Errors, missing `mise`, untrusted/broken configs, and
timeouts are ignored quietly (on failure the existing environment is left
untouched; untrusted project configs are skipped by mise without breaking the
sync). Set `Config.mise_sync = false` to disable it, or `Config.mise_debug =
true` to log synchronization issues at debug level.

## Web links

Port of `links.el` (`lua/links.lua`):

Git-related actions live under the `<Space>g` (`+Git`) prefix:

- `<Space>ol` / `:LinksBookmarks` — select and open a configured web bookmark
  (`Config.quick_links`), with a URL preview.
- `<Space>gc` — changed files (`git_files scope="modified"`).
- `<Space>gg` / `<Space>gs` — Neogit status.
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
| Markdown/Org/Text (grammar) | `harper-ls` | Optional grammar checking toggled with `<LocalLeader>wg`; install with `mise use -g harper-ls`. |
| Org | org.nvim (in-process) | No external server; `:checkhealth org`. |

When an LSP client attaches, its commands are buffer-local and live on the
local leader: `<,>x` code action, `<,>n` rename, `<,>f` format buffer,
`<,>F` (visual) format selection, `<,>h` hover, `<,>R` references,
`<,>S` workspace symbols. Standard `gd`, `gD`, `gT`, `gi`, `gr`, `K`, `gK` are
also only installed in LSP buffers; there are no global leader LSP bindings.
(If an LSP is later attached to Lisp alongside swank, `<,>x`/`<,>f` will shadow
swank's `<,>x*`/`<,>f*` prefixes; Common Lisp currently uses swank only.)

## Lillith

`.lisc` and `.liss` files are detected as filetype `lillith` and use the
tree-sitter grammar from `~/Code/cl-ruby/tree-sitter`.

- Parser library: built from the grammar and installed at
  `~/.local/share/nvim/site/parser/lillith.so` with:
  ```sh
  cd ~/Code/cl-ruby
  sh scripts/tree-sitter-lib.sh
  cp build/lib/lillith.so ~/.local/share/nvim/site/parser/lillith.so
  ```
- Queries: `queries/lillith/highlights.scm` and `injections.scm` in this
  config are symlinked to the project's `tree-sitter/queries/`, so `@cl(...)`
  escapes get Common Lisp injection highlighting from the `commonlisp` parser.

Rebuild/copy the parser again if the grammar changes.

## Debugging

Install debug adapters separately: LLVM `lldb-dap` (Odin), Delve `dlv` (Go),
and Metals' DAP (Scala). `<,>d` prefixes the debug mappings (`v` view, `b`/`B`
breakpoints, `c` continue, `n`/`i`/`o` step, `r` REPL, `w` watch).

## REPLs

`iron.nvim` provides terminal REPLs for Ruby and Scala. Its mappings are
buffer-local and live under the local leader (`,`):

| Key | Action |
| --- | --- |
| `<,>rw` / `<,>rf` / `<,>rh` | Toggle / focus / hide REPL |
| `<,>rR` / `<,>ri` / `<,>rc` / `<,>rq` | Restart / interrupt / clear / close |
| `<,>ee` / `<,>eb` / `<,>es` | Send definition / enclosing block / last statement |
| `<,>el` / `<,>ef` / `<,>ep` / `<,>em` / `<,>eu` | Send line / buffer / paragraph / motion / until cursor |
| `<,>er` (visual) | Send selection |
| `<,>a` | Alternate source/test file (Ruby, Scala, Go) |
| `<,>t` | Run current Ruby test file (RSpec or Minitest) / Scala test target (`sbt "testOnly ..."`) / Go package tests |
| `<,>b` / `<,>T` / `<,>r` | Go: build package / test under cursor / run main package |

Markdown buffers also get `<,>mR` (buffer render toggle) and `<,>mr` (global
render toggle) locally.

The Ruby console is auto-detected per project (Rails `bin/rails console`,
Hanami, `bin/console`, gemspec/bundler/pry, or plain `irb`), and the REPL opens
in a 33% right split. Ruby sending uses bracketed paste so multi-line forms
execute as one unit. `<,>t` in a Ruby test file runs only that file: RSpec uses
`bundle exec rspec <file>` (or `rspec <file>` without Bundler), while Minitest
uses `bin/rails test <file>` in Rails projects and `bundle exec ruby -Itest
<file>` otherwise. Detection checks file contents/path (`spec/`, `spec_helper`,
`RSpec.` vs `test/`, `test_helper`, `Minitest::`/`ActiveSupport::TestCase`),
then `Gemfile`/`Gemfile.lock` and project layout. Scala uses `sbt console` in
sbt projects and otherwise falls back to `scala`, `scala-cli repl`, or `sbt
console`. Go commands run from the nearest `go.mod` module root and target the
package containing the current buffer (`go build -o /dev/null ./pkg`,
`go test ./pkg`, `go test -run '^TestName$' ./pkg`, `go run ./cmd/...` for
`package main`; relative package paths are quoted when needed).

`swank.nvim` provides Common Lisp REPL, evaluation, SLDB debugging, inspector,
macroexpansion, cross-reference, tracing, and profiling support on SBCL
(Quicklisp is used when installed). Its buffer-local mappings also live under
`<LocalLeader>`: `<,>rr` start/connect, `<,>lc` connect, `<,>ld` disconnect,
`<,>ee` eval top-level form (or region in visual mode), `<,>el` eval last
expression, `<,>rw` toggle REPL, `<,>i*` inspect, `<,>x*` xref, `<,>f*`
load/compile, `<,>t*` trace, `<,>p*` profile, `<,>Tl` threads. `gd`, `K`, `gr`,
`gR`, and `<C-k>` are Swank fallbacks when no LSP client is attached, and
Blink.cmp receives completions from Swank in Lisp buffers. iron.nvim also ships
a built-in SBCL definition, but Common Lisp uses swank.nvim for the full SLIME
feature set.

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
