# Core keymaps

Buffers, windows, motion, terminal, diagnostics.

Defined mainly in `lua/config/keymaps.lua`. **Buffers ≠ tabpages** — `gt` / `gT` stay as real Vim tab keys.

Nav: [index](./README.md) · [git](./git.md) · [explorer](./explorer.md) · [telescope](./telescope.md) · [treesitter](./treesitter.md) · [lsp](./lsp.md) · [which-key](./which-key.md)

---

## Buffers

| Key | Mode | Action |
| --- | --- | --- |
| `<S-h>` | n | Previous buffer (`:bprevious`) |
| `<S-l>` | n | Next buffer (`:bnext`) |
| `]b` / `[b` | n | Next / previous buffer |
| `]B` / `[B` | n | Move current buffer right / left in bufferline |
| `]a` / `[a` | n | Next / previous argument (`:next` / `:previous`) |
| `]A` / `[A` | n | Last / first argument |
| `<leader>bd` | n | Delete current buffer (`:bdelete`) |
| `<leader>bo` | n | Delete other saved file buffers |
| `<leader>bi` | n | Delete hidden saved file buffers |

Pressed inside neo-tree (file tree or Org Browser), `<S-h>` / `<S-l>` / `[b` / `]b` cycle in the previous editor window instead. Running `:bnext` inside neo-tree makes it move the file into a split and, with `close_if_last_window`, could quit Neovim. Everywhere else they are plain `:bprevious` / `:bnext`.

`nvim .` still opens netrw. The hidden directory buffer netrw leaves listed is dropped as soon as the listing opens, so it never shows as a bufferline entry.

`[B` / `]B` follows LazyVim’s bufferline-reorder convention and is discoverable through `<leader>sk` by searching “Move buffer.” The previous first/last-buffer behavior and `<A-h>` / `<A-l>` reorder alternatives remain commented in config.

Bulk cleanup preserves the current buffer, every modified buffer, terminals, plugin/special buffers, and unlisted scratch buffers. “Hidden” means not displayed in any window on any tabpage; “other” can replace files shown in other windows while preserving the window layout.

Other commented alternates: force delete (`bdelete!`), `<leader>c` as buffer-delete, wipeout.

### Bufferline (UI)

Defined in `lua/plugins/bufferline.lua`. Visual bar of **buffers** (`mode = "buffers"`). Entries show only the filetype icon and filename; the modified/dirty marker moved to lualine. Cycle still uses `<S-h>` / `<S-l>` above — not `gt` / `gT` (those remain tabpages). Close with `<leader>bd` (close icons are off).

Optional later: enable `diagnostics = "nvim_lsp"` after LSP; Craftzdog-style `mode = "tabs"` is intentionally not used.

### Statusline (UI)

`lua/plugins/statusline.lua` keeps this exact left-to-right order: mode bubble (Vim or terminal icon), workspace bubble, Git-branch bubble, dirty flag, left-truncated relative file path plus nvim-navic method/property context, plain error/warning counts, a shared `line:column` + progress bubble, then one right bubble containing available Salesforce org/coverage, the language icon, and non-UTF-8 file encoding. LSP client names are intentionally omitted; Apex uses only the Salesforce cloud language icon.

Left-side bubbles use a right curve (``); right-side bubbles use a left curve (``). Footer accents are lifted 40% toward white: Normal/info `#66A1B9`, project/position `#99A9E4`, Git/Insert `#66BB66`, and center path `#668CA3`. Visual is intentionally darker purple `#8D80EF`; Replace, Command, and Terminal use `#E3B0C2`, `#F19D8F`, and `#CBE8A3`. Active mode text and final Salesforce/language text/icons are black.

### Cursor shape and blink

`lua/config/options.lua` requests a blinking block in Normal/Visual/Command modes, a 25%-width vertical caret in Insert mode, and a 20%-height horizontal dash in Replace/operator-pending mode. This is terminal-native and has no timer/plugin overhead.

VS Code’s exact `cursorBlinking = "expand"` animation scales the caret continuously on the y-axis. Terminal protocols cannot request that animation; the terminal also decides the effective blink cadence even though `guicursor` includes timing hints.

---

## Windows (splits)

| Key | Mode | Action |
| --- | --- | --- |
| `<C-h>` / `<C-l>` / `<C-j>` / `<C-k>` | n | Focus left / right / lower / upper |
| `ss` | n | **Horizontal** split |
| `sv` | n | **Vertical** split |
| `sh` / `sl` / `sj` / `sk` | n | Focus left / right / lower / upper (Craftzdog letters) |

`<C-hjkl>` and `s`+hjkl do the same focus — pick one muscle memory. `ss`/`sv` may delay one-key `s` (substitute) by `timeoutlen` (300 ms).

### Word wrap

| Key | Mode | Action |
| --- | --- | --- |
| `<leader>tw` | n | Toggle soft word wrap in the current window |

Enabling wrap also keeps `linebreak` and `breakindent` on, so text wraps at word boundaries with the original indentation. It does not modify the file. Find the mapping through `<leader>sk` by searching “word wrap.” LazyVim commonly uses `<leader>uw`, but this config reserves `<leader>u` for Undotree.

---

## Black-hole delete

Deletes that **don’t** overwrite the default yank register (`"_`).

| Key | Mode | Action |
| --- | --- | --- |
| `x` | n | Delete char → black hole |
| `<leader>d` | n, v | Delete → black hole |
| `<leader>D` | n | Delete to EOL → black hole (LSP buffers shadow this with type definition) |

Stock `d`/`c` still use registers. Yank history: [qol.md](./qol.md#yank-history-luapluginsyankylua).

---

## Search highlight

| Key | Mode | Action |
| --- | --- | --- |
| `<Esc>` | n | Clear search highlight (`:nohlsearch`) |

Project search lives in [telescope.md](./telescope.md) (`<leader>sg`, …).

---

## Motion comfort

| Key | Mode | Action |
| --- | --- | --- |
| `n` | n | Next search match, then center (`nzzzv`) |
| `N` | n | Previous search match, then center |
| `<C-d>` | n | Half page down, then center |
| `<C-u>` | n | Half page up, then center |

---

## Visual line move

| Key | Mode | Action |
| --- | --- | --- |
| `J` | v | Move selection down (overrides visual join) |
| `K` | v | Move selection up (overrides visual keyword lookup) |

---

## Terminal

Interactive shell buffer (not `:!`):

| Command / key | Action |
| --- | --- |
| `:terminal` | Open a terminal in the current window |
| `:split \| terminal` / `:vsplit \| terminal` | Terminal in a split |
| `<Esc><Esc>` | **t** — leave terminal-job mode → normal mode in that buffer (`<C-\><C-n>`) |

`:!cmd` only runs a one-shot shell command and returns; it does **not** enter terminal mode.

---

## hjkl training

| Key | Mode | Action |
| --- | --- | --- |
| `<left>` / `<right>` / `<up>` / `<down>` | n | Echo “Use h/l/k/j to move!” (no cursor move) |

---

## Diagnostics

Defined in `lua/config/keymaps.lua` (`vim.diagnostic.config` + maps). Works before LSP; maps are no-ops until a server or linter reports issues. Jump opens a float via `jump.on_jump` (not the deprecated `float = true` jump opt).

| Key | Mode | Action |
| --- | --- | --- |
| `]d` | n | Next diagnostic (float on jump) |
| `[d` | n | Previous diagnostic (float on jump) |
| `<leader>e` | n | Show diagnostic float at cursor |
| `<leader>td` | n | Toggle inline diagnostic virtual text |
| `<leader>ts` | n | Toggle diagnostic signs beside line numbers |

**Lists:** use [Trouble](./qol.md#trouble-luapluginstroublelua) (`<leader>xx` / `xX` / `xl`) instead of the old `<leader>q` loclist. `<leader>q…` is now [sessions](./qol.md#sessions-luapluginspersistencelua).

Display: virtual text on, underline from WARN+, severity-sorted, Nerd Font / ASCII signs. `<leader>td` hides only end-of-line messages; signs, underlines and `<leader>e` floats remain available. Search `<leader>sk` for “inline diagnostics.” Commented alts in config: `virtual_lines`, full underline.

`<leader>ts` hides/shows only diagnostic signs globally, restoring their configured glyphs when enabled again. Git signs, line numbers, the reserved sign column, inline messages, underlines, floats, and statusline counts are unchanged.

**Deeper guide** (display settings, quieting noise, Java non-project): [diagnostics/](../diagnostics/README.md).

Also: Telescope [`<leader>sd`](./telescope.md) searches diagnostics once they exist. LSP attach maps: [lsp.md](./lsp.md).

---

Nav: [index](./README.md) · [git](./git.md) · [explorer](./explorer.md) · [telescope](./telescope.md) · [treesitter](./treesitter.md) · [lsp](./lsp.md) · [qol](./qol.md) · [which-key](./which-key.md)
