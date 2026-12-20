--------------------------------------------------------------------------------
-- 1. Entry point
-- Runs first. Keep this thin: leaders + require the real config modules.
--------------------------------------------------------------------------------

-- Faster Lua module loading (Neovim built-in; safe to keep).
vim.loader.enable()

-- Must be set BEFORE any plugin that creates <leader> maps.
vim.g.mapleader = " " -- Space (LazyVim / Craftzdog / CodeOSS default)
-- vim.g.mapleader = "," -- classic Vim leader
-- vim.g.mapleader = "\\" -- awkward on many keyboards; often used as localleader instead

-- Buffer-local leader; keeps local maps out of the Space namespace.
vim.g.maplocalleader = "\\" -- common pair with Space leader
-- vim.g.maplocalleader = " " -- same as leader (simpler, fewer namespaces)
-- vim.g.maplocalleader = "," -- classic localleader if Space is taken

-- Tell UI plugins whether Nerd Font glyphs are available.
vim.g.have_nerd_font = true -- terminal uses a Nerd Font
-- vim.g.have_nerd_font = false -- ASCII / plain icons only

-- Neovim 0.13+ opens directories in its own `filetype=directory` browser while
-- netrw stays loaded; both grab the same buffer, leaving a listed "/" tab that
-- <leader>bd cannot close. Keep netrw as the only directory browser.
vim.g.loaded_nvim_dir_plugin = 1 -- netrw handles `nvim .` / :edit <dir>
-- vim.g.loaded_nvim_dir_plugin = nil -- use the 0.13 built-in browser (:help dir)

-- Loads lua/config/options.lua
require("config.options")
-- Loads lua/config/keymaps.lua (after leaders above so <leader> maps resolve)
require("config.keymaps")
-- Installs context-aware, buffer-local <localleader> project actions.
require("config.local_actions").setup()
-- Loads lua/config/lazy.lua (bootstraps the plugin manager)
require("config.lazy")
-- Loads lua/config/autocmds.lua
require("config.autocmds")
-- Home screen for `nvim <dir>` (project) and bare `nvim` (recent projects).
require("config.dashboard").setup()
-- Reveals dangerous invisible / confusable Unicode in code buffers.
require("config.gremlins").setup()
