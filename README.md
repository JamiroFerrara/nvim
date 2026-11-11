# JVIM

My Neovim configuration. It began as
[kickstart.nvim](https://github.com/nvim-lua/kickstart.nvim) and has grown into a
terminal-first editor with an org-mode knowledge base and AI agents wired into
it. It is built for one setup — WSL2, tmux, and the habits of a single user —
not as a distribution. Fork it, but expect to change it.

## What is in here

- **Editor** — catppuccin mocha with a transparency toggle, lualine, which-key,
  a snacks dashboard and zen mode, `fff` for files and telescope for the rest,
  treesitter, harpoon marks, flash motions.
- **Languages** — TypeScript/JavaScript through Neovim 0.11's own
  `vim.lsp.config` (`tsc`), Lua through Mason (`lua_ls`), Java through
  `nvim-java` (`jdtls`), Jai syntax; completion with `nvim-cmp` and LuaSnip,
  formatting with conform (`stylua`, `sleek`), debugging with `nvim-dap` and
  `dap-ui`. C# gets `omnisharp-extended-lsp` so definitions follow into
  decompiled sources, and `helpers/` adds .NET debugging and folding.
- **Git** — gitsigns for hunks, neogit and diffview for the bigger picture,
  lazygit in a tmux window.
- **Org** — [org.nvim](https://github.com/xheisenbugx/org.nvim) with project
  TODO views, agenda, capture and refile, an org-roam knowledge base under
  `~/org/roam`, and a browser dashboard served from inside nvim.
- **Agents** — `omp` instances started from a ticket, in a tmux pane beside the
  editor, and a voice card on the dashboard that starts one from speech.

## Requirements

| | |
|---|---|
| Neovim | **0.11 or newer** — the LSP setup uses `vim.lsp.config` / `vim.lsp.enable` |
| Basics | `git`, `make`, `unzip`, `rg`, a Nerd Font |
| tmux | assumed by the launch model and by several mappings; nvim runs without it, those keys do not |
| WSL2 | `win32yank.exe` in `~/.local/bin` for the system clipboard |
| `omp` | on `PATH` for the agent launches; without it the key prints an error |
| Optional | PulseAudio `parec` + whisper.cpp/Handy for voice, ngrok for the phone view |

Mason installs the language servers it manages on first start. `:Mason` shows
what is installed and what is missing.

## Install

The repo lives at `~/dotfiles/nvim`, and `~/.config/nvim` is a symlink to it:

```sh
ln -s ~/dotfiles/nvim ~/.config/nvim
nvim
```

The first start clones lazy.nvim and then the plugin set; nothing else has to be
run by hand. `:checkhealth` reports missing external tools.

## Launch modes

`init.lua` reads `vim.v.argv` for `+terminal`, so the same config can start as a
full editor or as a terminal-only shell:

| Command | What starts |
|---|---|
| `nvim` | the full editor: `lua/plugins` and `lua/terminal_plugins` |
| `nvim +terminal` | terminal only: `lua/terminal_plugins` only, no LSP, treesitter loading on demand |
| `nvim +terminal <cmd>` | terminal only, running `<cmd>` in the terminal buffer |

`.tmux.conf` sets `default-command "nvim +terminal"`, so every new tmux pane is
a terminal with the editor's mappings wrapped around it. That is also how the
`<leader>ai` agent pane starts. In that mode `<C-p>` opens the file finder at
the terminal's working directory and replaces the buffer (or the tmux pane, in
terminal-only mode) with the file, `<C-g>` live-greps, and the `make`/`run`
keys send their command to the shell running underneath.

## Layout

```
init.lua                  options, leader, lazy setup, terminal-only switch
lua/
  loaders/lazy.lua        lazy.nvim bootstrap
  loaders/mappings.lua    applies lua/mappings.lua
  mappings.lua            every keyboard mapping, grouped by mode
  autocommands.lua        yank highlight, focus, terminals, filetypes
  highlights.lua          small highlight overrides
  ui.lua                  lazy.nvim's UI options
  plugins/                the editor plugin set (skipped in terminal-only mode)
  terminal_plugins/       the always-on set: theme, treesitter, pickers, terminal tools
  helpers/                local modules
    org/                  the org subsystem: views, capture, web server, agents
  health.lua              :checkhealth entry
```

Plugin files under `lua/plugins` and `lua/terminal_plugins` are ordinary
lazy.nvim specs, one plugin (or one tight group) per file. Anything in
`lua/plugins/unused` is kept for reference and is not loaded with the rest.

## Keys

`<leader>` and `<localleader>` are both **space**. Press `<leader>` alone and
which-key shows the group; the table lists the prefixes, not every key.

| Prefix | What it reaches |
|---|---|
| `<leader>o` | org: `ot` todo view, `oa` agenda, `oc` capture, `ob` dashboard, `op` preview, `oR` roam, `ov` agent runs |
| `<leader>a` | AI: `ai` launch an agent on a ticket, `aj` jump to its pane, `aa` chat, `ac` Copilot |
| `<leader>f` | find/format: `fb` format buffer, `fw` live grep, `fml` make it rain |
| `<leader>g` | git: `gs` status picker, `gg` neogit UI, `gj`/`gk` hunks, `gd` diff, `gp` preview, `gr` reset |
| `<leader>l` | LSP: `lr` rename, `la` code action, `ll` hover, `lo` outline, `le`/`lE` diagnostics, `lR` restart |
| `<leader>m` | harpoon marks and the `make` targets (`mb`, `mr`, `mt`, …) |
| `<leader>e` | neo-tree; `<leader>w` closes the other windows; `<leader>q` writes and opens a terminal |
| `<leader>t` | `tt` transparency; `<C-z>` zen |

`lua/mappings.lua` also remaps a large amount of normal-mode muscle memory
(`H`/`L` to line ends, `s`/`f` to search, bracket and quote text objects) and
the terminal mode (`Esc` or `kj` to leave it, `<C-u>` to reach the leader).
Read that file — it is the real key reference.

## Org and the agent

The vault is `~/org`: project boards in `~/org/projects`, the knowledge base in
`~/org/roam`. A board entry is a ticket with an `:ID:`; `:OMP_SESSION:` and
`:OMP_LAUNCH:` on it record the agent run it belongs to.

- `<leader>ot` opens the TODO view for the project of the current directory,
  `<leader>oa` the agenda, `<leader>oc` the project capture.
- `<leader>ai` on a headline starts an `omp` instance on that ticket in a tmux
  pane to the right, seeded with the ticket's `:ID:` and file. It propagates
  down to the takeable leaves under the headline; a selection or a level with
  several tickets starts one orchestrator instead of one pane per ticket.
- `<leader>aj` in an org buffer jumps to the pane running that headline;
  `<leader>ov` shows what every run is doing.
- The agent writes its result back into the ticket: state, a summary block, and
  any related tickets. `TEST` means it is waiting for your validation.

The rules live in omp skills (`omp-org-ticket`, `omp-orchestrator`,
`wayfinder`) and are appended to the agent's system prompt, so the write-back
format is not something to remember — it is enforced there.

## Browser views

`<leader>ob` starts a loopback HTTP server inside nvim and opens the dashboard:
every open ticket in the vault, sectioned, with buttons to change state, edit or
delete an entry, and to open the node beside it (`<leader>op` renders a single
node). `<leader>oR` opens the roam notes and the graph. Pages follow the vault
through an `fs` watcher and hot-reload their own assets. `:OrgWebShare` exposes
the same pages through an ngrok tunnel for a phone and shows the QR code;
`g:org_web_share = false` keeps them on loopback.

The dashboard's voice card records through nvim, transcribes with Handy's model,
whisper.cpp or the Windows recognizer, shows the words before they are sent, and
hands the approved sentence to a running agent. See `docs/jarvis.md` for the
whole design.

## Extending it

- **A plugin**: add `lua/plugins/<name>.lua` returning a lazy spec, with
  `enabled = not _G.NVIM_TERMINAL_ONLY` if it makes no sense without files.
- **A key**: add it to the right mode table in `lua/mappings.lua`; the loader
  applies the table and keeps `desc` for which-key.
- **Formatting**: `stylua` is the source of truth (`.stylua.toml`, 160 columns,
  single quotes). Enable the commit hook once with
  `git config core.hooksPath .githooks`; CI checks only the Lua files a change
  touches.

## Docs

`docs/jarvis.md` — the dashboard's voice card. `TODO.md` — notes on what is
being changed. `AGENTS.md` — the conventions an automated agent follows when
editing this repo.
