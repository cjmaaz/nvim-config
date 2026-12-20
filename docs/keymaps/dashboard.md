# Dashboard

A keyboard-driven home screen. Defined in `lua/config/dashboard.lua`; no plugin.

Nav: [index](./README.md) · [explorer](./explorer.md) · [telescope](./telescope.md) · [qol (sessions)](./qol.md#sessions-luapluginspersistencelua)

---

## When it opens

| Launch | Result |
| --- | --- |
| `nvim .` / `nvim <dir>` | **Project view** for that directory (it becomes the cwd) |
| bare `nvim` | **Workspace view**: recent projects |
| `nvim file`, stdin, `-c` / `+cmd`, `--headless` | Nothing — exactly what you asked for |
| `:Dashboard` / `<leader>qh` | Project view for the current directory |
| `:Dashboard!` / `<leader>qH` | Workspace view |

Each section is drawn in a rounded box; every border uses one color (`DashboardBorder`, from `ui_chrome.border_fg`).

## Keys (inside the dashboard)

`j` / `k` (also `<Down>` / `<Up>`, `<C-n>` / `<C-p>`) jump between selectable rows; `<CR>` runs the row under the cursor. Every row also has its own key.

### Project view

| Key | Section | Action |
| --- | --- | --- |
| `/` | Search | Telescope `find_files` in this project |
| `1`–`9` | Recent files | Open that file (recent files from `v:oldfiles` under this directory) |
| `e` | Explorer | netrw (`:Explore`) — always listed |
| `n` | Explorer | neo-tree sidebar — listed when the plugin command exists |
| `y` | Explorer | Yazi float — listed when the `yazi` binary and plugin exist |
| `p` | Projects | Telescope picker over recent projects |
| `s` | Projects | Restore the saved session for this directory (shown only if one exists) |
| `l` | Maintenance | `:Lazy` (press `U` there to update all) |
| `m` | Maintenance | `:Mason` (press `U` there to update all) |

### Workspace view

| Key | Section | Action |
| --- | --- | --- |
| `/` | Search | Telescope picker over recent projects |
| `1`–`9` | Recent projects | `cd` into that project and show its project view |
| `r` | Recent projects | Restore the session for the current directory, otherwise the last session |
| `l` / `m` | Maintenance | `:Lazy` / `:Mason` |

## Where projects come from

Saved `persistence.nvim` sessions: each session file records the directory it was saved in. Branch-specific session files collapse into one project; directories that no longer exist are skipped. A project appears after you have opened files in it and quit.

## Notes

- The empty startup buffer is removed when the dashboard opens, so it never shows as a bufferline entry.
- Window options (numbers, cursorline, …) are restored when you leave the dashboard.
- Bare `nvim` used to restore a session automatically; it now shows this screen and `r` restores it. (The old check compared `vim.v.argv` to one entry, which is never true in a terminal where Neovim runs as `nvim --embed`, so it did not fire.)
