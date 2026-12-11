# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

A personal Neovim configuration forked from [kickstart.nvim](https://github.com/nvim-lua/kickstart.nvim). There is no build step and no test suite — it is config code loaded by Neovim at startup. "Running" it means launching `nvim`; mistakes surface as Lua errors on startup or via `:checkhealth`.

**Requires Neovim 0.12+.** The config uses the built-in `vim.pack` plugin manager and native `vim.lsp.config`/`vim.lsp.enable`, neither of which exists on 0.11. `lua/kickstart/health.lua` enforces this.

## Commands

- Format Lua: `stylua .` (settings in `.stylua.toml`: 2-space indent, single quotes, no call parens, 160 col). `stylua` is installed via Mason inside Neovim, so it may not be on the shell `PATH` until after the first launch.
- Check formatting without writing: `stylua --check .`
- Verify config after a change: `nvim --headless +q` (exits non-zero / prints errors on a broken config). To syntax-check only without executing: `nvim --headless -c "lua assert(loadfile('init.lua'))" -c "qa"`.
- Plugins (inside Neovim): `:lua vim.pack.update()` to update, `:lua vim.pack.update(nil, { offline = true })` to inspect state offline. `:Mason` for LSP servers & tools. `:checkhealth` (`:checkhealth kickstart` for this config's own check).

The `.github/workflows/stylua.yml` action is inherited from upstream and gated to the `nvim-lua/kickstart.nvim` repo, so it does **not** run on this fork — run `stylua` locally before committing.

Upstream kickstart is the `upstream` remote: `git fetch upstream && git log --oneline HEAD..upstream/master` to see what's new, then `git merge upstream/master`. Conflicts usually land in the commented-out example entries of the `servers` table.

## Architecture

- **`init.lua`** is the entire config. It is split into ten `do ... end` blocks labelled `SECTION 1` … `SECTION 10` (Options, Keymaps & autocmds, Plugin-manager intro, UI plugins, Search/nav, LSP, Formatting, Autocomplete, Treesitter, Optional examples). The `do`-blocks scope locals so sections stay independent. Almost every change lands in one of these sections.
- **Plugins use `vim.pack`, not `lazy.nvim`.** There is no central plugin table. To add a plugin: call `vim.pack.add { gh 'owner/repo' }` in the relevant section, then `require('plugin').setup { ... }` immediately after. `gh()` (defined after SECTION 3) just prepends `https://github.com/`. `vim.pack.add` is imperative and de-duplicates, so a shared dependency (e.g. `plenary.nvim`) can be listed by multiple sections safely. Build steps (fzf-native, LuaSnip, treesitter) are handled by the `PackChanged` autocommand in SECTION 3.
- Plugin versions are pinned in **`nvim-pack-lock.json`** (tracked in this fork; `.gitignore` deliberately un-ignores it).
- **`lua/kickstart/plugins/`** — optional upstream plugin modules, activated only when explicitly `require`d at the bottom of SECTION 10. Currently `autopairs` and `debug` are enabled; `indent_line`, `lint`, `neo-tree` exist but are commented out. (gitsigns and its recommended keymaps are configured inline in SECTION 4.)
- **`debug.lua` is rewritten for Rust** (upstream targets Go — expect merge conflicts there). It installs `codelldb` via `mason-nvim-dap` and defines `dap.configurations.rust` as `Cargo: ...` entries that build with cargo asynchronously (JSON message format → list of executables), pick one, then launch. They're metatables with `__call`, which nvim-dap resolves inside a coroutine — keep any new async work coroutine-based. The `codelldb` handler strips `rust` from mason-nvim-dap's generic "Path to executable" configs. The installed codelldb (1.12.x) requires `args` as a list, not a string.
- **`lua/custom/plugins/`** — `init.lua` there auto-`require`s every other `*.lua` file in the directory, but the `require 'custom.plugins'` line in SECTION 10 is commented out, so the directory is currently inert. New customizations are added inline to `init.lua` instead.
- **`lua/kickstart/health.lua`** — backs `:checkhealth kickstart`.
- **Icons come from `mini.icons`** (SECTION 4, gated on `vim.g.have_nerd_font`), which also mocks `nvim-web-devicons` for plugins that `require` it (telescope, diffview, …). Don't add `nvim-web-devicons` back.

## LSP setup (SECTION 6)

- The `servers` table maps language-server names (`vim.lsp.Config` entries) to per-server overrides. `vim.tbl_keys(servers)` is fed to `mason-tool-installer` for auto-install, and the `for name, server` loop calls `vim.lsp.config(name, server)` + `vim.lsp.enable(name)`. **To add a server, add an entry to `servers`** — install and enable are automatic.
- Pure tools that are *not* language servers (formatters, etc.) go in the `vim.list_extend(ensure_installed, { ... })` list, **not** in `servers` — currently `prettier` lives there.
- **TypeScript is the exception**: handled by `typescript-tools.nvim` (set up at the end of SECTION 6), not by `tsc`/`ts_ls` in the `servers` table.
- `julials` swaps `cmd[1]` to a dedicated julia binary, if present, by patching the resolved `vim.lsp.config.julials.cmd` after the enable loop.
- **Auto-hover**: in the `LspAttach` callback, a `CursorHold` autocmd shows the hover popup when the cursor rests on a function/method *call* (detected via `vim.lsp.semantic_tokens.get_at_pos()`, so servers without semantic tokens don't get it). It skips declarations and won't cover an already-open focusable float. `K` is remapped to the same rounded-border hover.
- Diagnostics render as **virtual lines** (`vim.diagnostic.config` in SECTION 2) — the built-in replacement for the old `lsp_lines.nvim` plugin.

## Formatting (SECTION 7)

`conform.nvim` formats on save for every filetype **except C/C++** (`disable_filetypes` in `format_on_save`). `formatters_by_ft` maps Lua → `stylua` and the web filetypes and Markdown → `prettier`. A new formatter must also be installed by Mason — add it to the `ensure_installed` list in SECTION 6.

## Local customizations beyond stock kickstart

Easy to miss, and what distinguishes this fork:
- Wayland clipboard via `wl-clipboard` (`vim.g.clipboard` block in SECTION 1; assumes `wl-copy`/`wl-paste` exist).
- `mouse = 'n'` — mouse enabled only in normal mode.
- Keymaps: `jk` exits insert mode; `<C-d>`/`<C-u>` re-centre the view; `<leader>?` shows buffer-local keymaps.
- Cargo runner (end of SECTION 2): `<leader>c{b,c,l,r,t}` and `:Cargo` run cargo in a reusable bottom terminal split from the project root. Neovim's bundled Rust ftplugin defines its own buffer-local `:Cargo`/`:Cbuild`/`:Crun`/…; they are routed into the same split via `g:cargo_shell_command_runner = 'CargoTerminal'` rather than overridden.
- `gruvbox` colorscheme (replaces upstream's `tokyonight`).
- Extra plugins added inline: `neogit` (+ `diffview`), `vim-slime` (tmux target), `obsidian.nvim` (vault at `~/vaults/sylv_sync/`), `typescript-tools.nvim`.
- Web language servers (`html`, `cssls`, `emmet_ls`) and `prettier` added for frontend work.

## Conventions

- Match the existing kickstart comment style and density when editing `init.lua` — it is heavily annotated by design.
- Keep `stylua` formatting clean. Commit `nvim-pack-lock.json` changes deliberately (a lockfile bump is a real change, not noise).
