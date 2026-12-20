--------------------------------------------------------------------------------
-- Dashboard — a keyboard-driven home screen drawn in a scratch buffer.
--   `nvim <dir>`  → project mode: file search, recent files (1-9), explorers,
--                   project switcher, Lazy / Mason.
--   bare `nvim`   → workspace mode: project search, recent projects (1-9),
--                   session restore, Lazy / Mason.
-- Sections are boxed with one border color (`DashboardBorder`).
-- Projects come from saved persistence.nvim sessions (their `cd` line).
-- Cheatsheet: docs/keymaps/dashboard.md
--------------------------------------------------------------------------------

local api = vim.api
local uv = vim.uv or vim.loop

local M = {}

local ns = api.nvim_create_namespace("config_dashboard")
local MAX_WIDTH = 72 -- widest box, borders included
local MAX_ITEMS = 9 -- recent files / projects get keys 1-9

-- Window options that would otherwise make the dashboard look like a code window.
local WINDOW_OPTIONS = {
  number = false,
  relativenumber = false,
  signcolumn = "no",
  foldcolumn = "0",
  statuscolumn = "",
  cursorline = true,
  cursorcolumn = false,
  colorcolumn = "",
  list = false,
  wrap = false,
  spell = false,
}

--------------------------------------------------------------------------------
-- Highlights: every border/title line uses one color.
--------------------------------------------------------------------------------

local function apply_highlights()
  local chrome = require("config.ui_chrome")
  api.nvim_set_hl(0, "DashboardBorder", { fg = chrome.border_fg })
  -- api.nvim_set_hl(0, "DashboardBorder", { fg = chrome.divider_fg }) -- quieter frame
  api.nvim_set_hl(0, "DashboardHeader", { fg = chrome.title_fg, bold = true })
  api.nvim_set_hl(0, "DashboardKey", { fg = chrome.rose, bold = true })
  api.nvim_set_hl(0, "DashboardText", { fg = chrome.panel_fg })
  api.nvim_set_hl(0, "DashboardMuted", { fg = chrome.dimmed3 })
end

--------------------------------------------------------------------------------
-- Data sources
--------------------------------------------------------------------------------

local function realpath(path)
  return uv.fs_realpath(path) or path
end

local function sessions_dir()
  local ok, config = pcall(require, "persistence.config")
  if ok and config.options and config.options.dir then
    return config.options.dir
  end
  return vim.fn.stdpath("state") .. "/sessions/"
end
-- Overridable seam for tests.
M.sessions_dir = sessions_dir

--- Directories (newest first) recorded by saved sessions, de-duplicated across
--- branch-specific session files.
---@param limit? integer
---@return { dir: string, time: integer }[]
function M.recent_projects(limit)
  local dir = M.sessions_dir()
  local newest = {}
  for _, session in ipairs(vim.fn.glob(dir .. "*.vim", false, true)) do
    local stat = uv.fs_stat(session)
    local cwd
    for _, line in ipairs(vim.fn.readfile(session, "", 40)) do
      local target = line:match("^cd (.+)$")
      if target then
        cwd = vim.fn.fnamemodify(vim.fn.expand((target:gsub("\\(.)", "%1"))), ":p"):gsub("/$", "")
        break
      end
    end
    if stat and cwd and cwd ~= "" and vim.fn.isdirectory(cwd) == 1 then
      local time = stat.mtime.sec
      if not newest[cwd] or newest[cwd] < time then
        newest[cwd] = time
      end
    end
  end

  local projects = {}
  for path, time in pairs(newest) do
    table.insert(projects, { dir = path, time = time })
  end
  table.sort(projects, function(a, b)
    if a.time == b.time then
      return a.dir < b.dir
    end
    return a.time > b.time
  end)
  if limit and #projects > limit then
    projects = vim.list_slice(projects, 1, limit)
  end
  return projects
end

--- Recently edited files that live under `root`.
---@param root string
---@param limit integer
---@return string[]
function M.recent_files(root, limit)
  root = realpath(root):gsub("/+$", "")
  local prefix = root .. "/"
  local files, seen = {}, {}
  for _, path in ipairs(vim.v.oldfiles or {}) do
    if #files >= limit then
      break
    end
    if vim.fn.filereadable(path) == 1 then
      local real = realpath(path)
      if real:sub(1, #prefix) == prefix and not real:find("/.git/", 1, true) and not seen[real] then
        seen[real] = true
        table.insert(files, real)
      end
    end
  end
  return files
end

local function session_file()
  local ok, persistence = pcall(require, "persistence")
  if not ok then
    return nil
  end
  for _, file in ipairs({ persistence.current(), persistence.current({ branch = false }) }) do
    if vim.fn.filereadable(file) == 1 then
      return file
    end
  end
end

--------------------------------------------------------------------------------
-- Actions
--------------------------------------------------------------------------------

local function notify(message, level)
  vim.notify(message, level or vim.log.levels.INFO, { title = "Dashboard" })
end

function M.pick_project()
  local projects = M.recent_projects()
  if #projects == 0 then
    return notify("No saved sessions yet. Projects appear here after you open files in them.", vim.log.levels.WARN)
  end
  local pickers = require("telescope.pickers")
  local finders = require("telescope.finders")
  local conf = require("telescope.config").values
  local actions = require("telescope.actions")
  local action_state = require("telescope.actions.state")
  pickers
    .new({}, {
      prompt_title = "Projects",
      finder = finders.new_table({
        results = projects,
        entry_maker = function(project)
          local display = vim.fn.fnamemodify(project.dir, ":~")
          return { value = project.dir, display = display, ordinal = display }
        end,
      }),
      sorter = conf.generic_sorter({}),
      attach_mappings = function(prompt_bufnr)
        actions.select_default:replace(function()
          local entry = action_state.get_selected_entry()
          actions.close(prompt_bufnr)
          if entry then
            M.open_project(entry.value)
          end
        end)
        return true
      end,
    })
    :find()
end

function M.open_project(dir)
  if vim.fn.isdirectory(dir) ~= 1 then
    return notify("Directory no longer exists: " .. dir, vim.log.levels.ERROR)
  end
  M.open({ dir = dir })
end

local function restore_session(last)
  local persistence = require("persistence")
  if last and not session_file() then
    persistence.load({ last = true })
  else
    persistence.load()
  end
end

local function find_files(root)
  return function()
    require("telescope.builtin").find_files({ cwd = root })
  end
end

local function command(cmd)
  return function()
    vim.cmd(cmd)
  end
end

--------------------------------------------------------------------------------
-- Content
--------------------------------------------------------------------------------

---@class DashboardRow
---@field key? string
---@field icon? string
---@field icon_hl? string
---@field label string
---@field detail? string
---@field run? fun()

local function file_icon(path)
  local ok, devicons = pcall(require, "nvim-web-devicons")
  if not (vim.g.have_nerd_font and ok) then
    return nil
  end
  local name = vim.fn.fnamemodify(path, ":t")
  local icon, hl = devicons.get_icon(name, vim.fn.fnamemodify(path, ":e"), { default = true })
  return icon, hl
end

local function explorer_rows(root)
  local rows = {
    {
      key = "e",
      icon = vim.g.have_nerd_font and "󰉋" or nil,
      label = "netrw",
      detail = "built-in",
      run = command("Explore " .. vim.fn.fnameescape(root)),
    },
  }
  if vim.fn.exists(":Neotree") == 2 then
    table.insert(rows, {
      key = "n",
      icon = vim.g.have_nerd_font and "󰙅" or nil,
      label = "neo-tree",
      detail = "sidebar",
      run = command("Neotree filesystem focus left"),
    })
  end
  if vim.fn.executable("yazi") == 1 and vim.fn.exists(":Yazi") == 2 then
    table.insert(rows, {
      key = "y",
      icon = vim.g.have_nerd_font and "󰇥" or nil,
      label = "yazi",
      detail = "floating",
      run = command("Yazi cwd"),
    })
  end
  return rows
end

local function maintenance_rows()
  return {
    { key = "l", icon = vim.g.have_nerd_font and "󰒲" or nil, label = "Lazy", detail = "plugins · U updates all", run = command("Lazy") },
    { key = "m", icon = vim.g.have_nerd_font and "" or nil, label = "Mason", detail = "tools · U updates all", run = command("Mason") },
  }
end

---@return { title: string, rows: DashboardRow[] }[]
local function build_sections(mode, root)
  local sections = {}

  if mode == "project" then
    table.insert(sections, {
      title = "Search",
      rows = {
        { key = "/", icon = vim.g.have_nerd_font and "" or nil, label = "Find files in this project", run = find_files(root) },
      },
    })

    local rows = {}
    for index, path in ipairs(M.recent_files(root, MAX_ITEMS)) do
      local icon, hl = file_icon(path)
      table.insert(rows, {
        key = tostring(index),
        icon = icon,
        icon_hl = hl,
        label = vim.fn.fnamemodify(path, ":t"),
        detail = vim.fn.fnamemodify(path, ":h"):sub(#realpath(root) + 2),
        run = function()
          vim.cmd("edit " .. vim.fn.fnameescape(path))
        end,
      })
    end
    if #rows == 0 then
      rows = { { label = "No recent files in this project yet" } }
    end
    table.insert(sections, { title = "Recent files", rows = rows })

    table.insert(sections, { title = "Explorer", rows = explorer_rows(root) })

    local project_rows = {
      { key = "p", icon = vim.g.have_nerd_font and "" or nil, label = "Switch project", run = M.pick_project },
    }
    if session_file() then
      table.insert(project_rows, {
        key = "s",
        icon = vim.g.have_nerd_font and "󰦛" or nil,
        label = "Restore session for this directory",
        run = function()
          restore_session(false)
        end,
      })
    end
    table.insert(sections, { title = "Projects", rows = project_rows })
  else
    table.insert(sections, {
      title = "Search",
      rows = {
        { key = "/", icon = vim.g.have_nerd_font and "" or nil, label = "Search projects", run = M.pick_project },
      },
    })

    local rows = {}
    for index, project in ipairs(M.recent_projects(MAX_ITEMS)) do
      table.insert(rows, {
        key = tostring(index),
        icon = vim.g.have_nerd_font and "" or nil,
        label = vim.fn.fnamemodify(project.dir, ":t"),
        detail = vim.fn.fnamemodify(vim.fn.fnamemodify(project.dir, ":h"), ":~"),
        run = function()
          M.open_project(project.dir)
        end,
      })
    end
    if #rows == 0 then
      rows = { { label = "No saved projects yet" } }
    end
    table.insert(rows, {
      key = "r",
      icon = vim.g.have_nerd_font and "󰦛" or nil,
      label = "Restore last session",
      run = function()
        restore_session(true)
      end,
    })
    table.insert(sections, { title = "Recent projects", rows = rows })
  end

  table.insert(sections, { title = "Maintenance", rows = maintenance_rows() })
  return sections
end

--------------------------------------------------------------------------------
-- Layout
--------------------------------------------------------------------------------

local function display_width(text)
  return vim.fn.strdisplaywidth(text)
end

--- Keep the tail of `text` so the most specific part of a path stays visible.
local function fit_tail(text, max)
  if max <= 0 then
    return ""
  end
  if display_width(text) <= max then
    return text
  end
  local chars = vim.fn.strchars(text)
  local start = 1
  while start < chars and display_width("…" .. vim.fn.strcharpart(text, start)) > max do
    start = start + 1
  end
  return "…" .. vim.fn.strcharpart(text, start)
end

---@param state table
---@param width integer
---@param height integer
---@return string[] lines, table[] marks, table<integer, DashboardRow> rowmap
local function layout(state, width, height)
  local box = math.max(30, math.min(MAX_WIDTH, width - 4)) -- outer width including borders
  local inner = box - 4 -- text area between "│ " and " │"
  local left = string.rep(" ", math.max(0, math.floor((width - box) / 2)))

  local lines, marks, rowmap = {}, {}, {}

  --- segments: { text, hl? }[]
  local function emit(segments, row)
    local text = left
    for _, segment in ipairs(segments) do
      if segment[2] then
        table.insert(marks, { #lines, #text, #text + #segment[1], segment[2] })
      end
      text = text .. segment[1]
    end
    table.insert(lines, text)
    if row then
      rowmap[#lines] = row
    end
  end

  local function center(text, hl)
    local pad = string.rep(" ", math.max(0, math.floor((box - display_width(text)) / 2)))
    emit({ { pad }, { text, hl } })
  end

  -- Header
  center(state.title, "DashboardHeader")
  center(state.subtitle, "DashboardMuted")
  emit({})

  for _, section in ipairs(state.sections) do
    local fill = box - 2 -- between the two corner glyphs
    local title = fit_tail(section.title, fill - 4)
    emit({
      { "╭─ " .. title .. " " .. string.rep("─", fill - display_width(title) - 3) .. "╮", "DashboardBorder" },
    })

    for _, row in ipairs(section.rows) do
      local content = {}
      local used = 0
      local function push(text, hl)
        if text ~= "" then
          table.insert(content, { text, hl })
          used = used + display_width(text)
        end
      end

      if row.key then
        push("[" .. row.key .. "]", "DashboardKey")
        push(" ")
      end
      if row.icon then
        push(row.icon, row.icon_hl or "DashboardText")
        push(" ")
      end
      local label = fit_tail(row.label, inner - used)
      push(label, row.key and "DashboardText" or "DashboardMuted")
      if row.detail and row.detail ~= "" then
        local room = inner - used - 2
        if room > 1 then
          push("  ")
          push(fit_tail(row.detail, room), "DashboardMuted")
        end
      end

      local segments = { { "│", "DashboardBorder" }, { " " } }
      vim.list_extend(segments, content)
      table.insert(segments, { string.rep(" ", math.max(0, inner - used)) })
      table.insert(segments, { " " })
      table.insert(segments, { "│", "DashboardBorder" })
      emit(segments, row.run and row or nil)
    end

    emit({ { "╰" .. string.rep("─", box - 2) .. "╯", "DashboardBorder" } })
    emit({})
  end

  -- Vertical placement: bias toward the upper third.
  local top = math.max(1, math.floor((height - #lines) / 3))
  local padded, shifted_marks, shifted_rowmap = {}, {}, {}
  for _ = 1, top do
    table.insert(padded, "")
  end
  vim.list_extend(padded, lines)
  for _, mark in ipairs(marks) do
    table.insert(shifted_marks, { mark[1] + top, mark[2], mark[3], mark[4] })
  end
  for line, row in pairs(rowmap) do
    shifted_rowmap[line + top] = row
  end
  return padded, shifted_marks, shifted_rowmap
end

local function first_row_line(rowmap)
  local first
  for line in pairs(rowmap) do
    if not first or line < first then
      first = line
    end
  end
  return first
end

local function render(buf, state)
  local win = vim.fn.bufwinid(buf)
  if win == -1 or not api.nvim_buf_is_valid(buf) then
    return
  end
  local lines, marks, rowmap = layout(state, api.nvim_win_get_width(win), api.nvim_win_get_height(win))
  state.rowmap = rowmap

  vim.bo[buf].modifiable = true
  api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].modifiable = false

  api.nvim_buf_clear_namespace(buf, ns, 0, -1)
  for _, mark in ipairs(marks) do
    api.nvim_buf_set_extmark(buf, ns, mark[1], mark[2], { end_col = mark[3], hl_group = mark[4] })
  end

  local cursor = api.nvim_win_get_cursor(win)[1]
  if not rowmap[cursor] then
    cursor = state.cursor_line and rowmap[state.cursor_line] and state.cursor_line or first_row_line(rowmap)
  end
  if cursor then
    pcall(api.nvim_win_set_cursor, win, { cursor, 0 })
  end
end

--------------------------------------------------------------------------------
-- Opening
--------------------------------------------------------------------------------

local function bind_keys(buf, state)
  local function map(lhs, run)
    vim.keymap.set("n", lhs, run, { buffer = buf, nowait = true, silent = true, desc = "Dashboard" })
  end
  for _, section in ipairs(state.sections) do
    for _, row in ipairs(section.rows) do
      if row.key and row.run then
        map(row.key, row.run)
      end
    end
  end
  map("<CR>", function()
    local row = state.rowmap and state.rowmap[api.nvim_win_get_cursor(0)[1]]
    if row then
      row.run()
    end
  end)

  -- Move between selectable rows instead of stopping on borders and blank lines.
  local function step(direction)
    return function()
      local lines = {}
      for line in pairs(state.rowmap or {}) do
        table.insert(lines, line)
      end
      table.sort(lines)
      if #lines == 0 then
        return
      end
      local current = api.nvim_win_get_cursor(0)[1]
      local target = direction > 0 and lines[1] or lines[#lines]
      for index = direction > 0 and 1 or #lines, direction > 0 and #lines or 1, direction do
        local line = lines[index]
        if (direction > 0 and line > current) or (direction < 0 and line < current) then
          target = line
          break
        end
      end
      api.nvim_win_set_cursor(0, { target, 0 })
    end
  end
  for _, lhs in ipairs({ "j", "<Down>", "<C-n>" }) do
    map(lhs, step(1))
  end
  for _, lhs in ipairs({ "k", "<Up>", "<C-p>" }) do
    map(lhs, step(-1))
  end
end

---@param opts? { dir?: string }
function M.open(opts)
  opts = opts or {}
  local win = api.nvim_get_current_win()

  local mode, root = "workspace", vim.uv.cwd()
  if opts.dir then
    root = vim.fn.fnamemodify(opts.dir, ":p"):gsub("(.)/$", "%1")
    local ok, err = pcall(vim.cmd.cd, root)
    if not ok then
      return notify("Could not enter " .. root .. ": " .. tostring(err), vim.log.levels.ERROR)
    end
    mode = "project"
  end

  apply_highlights()
  local state = {
    mode = mode,
    root = root,
    title = mode == "project" and vim.fn.fnamemodify(root, ":t") or "Neovim",
    subtitle = mode == "project" and vim.fn.fnamemodify(root, ":~") or "Pick a project to continue",
    sections = build_sections(mode, root),
  }

  local buf = api.nvim_create_buf(false, true)
  vim.bo[buf].buftype = "nofile"
  vim.bo[buf].bufhidden = "wipe"
  vim.bo[buf].swapfile = false
  vim.bo[buf].buflisted = false
  vim.bo[buf].modifiable = false

  local previous = api.nvim_win_get_buf(win)
  local ok, err = pcall(api.nvim_win_set_buf, win, buf)
  if not ok then
    api.nvim_buf_delete(buf, { force = true })
    return notify("Could not open the dashboard here: " .. tostring(err), vim.log.levels.WARN)
  end
  -- The empty [No Name] buffer Neovim starts with would linger as a bufferline entry.
  if
    previous ~= buf
    and api.nvim_buf_is_valid(previous)
    and vim.bo[previous].buflisted
    and vim.bo[previous].buftype == ""
    and not vim.bo[previous].modified
    and api.nvim_buf_get_name(previous) == ""
    and api.nvim_buf_line_count(previous) == 1
    and api.nvim_buf_get_lines(previous, 0, 1, false)[1] == ""
    and #vim.fn.win_findbuf(previous) == 0
  then
    pcall(api.nvim_buf_delete, previous, {})
  end

  -- Remember the window's own options so the next buffer is not affected.
  local original = {}
  for name, value in pairs(WINDOW_OPTIONS) do
    original[name] = vim.wo[win][name]
    vim.wo[win][name] = value
  end

  local group = api.nvim_create_augroup("config_dashboard_" .. buf, { clear = true })
  api.nvim_create_autocmd("BufWinLeave", {
    group = group,
    buffer = buf,
    once = true,
    callback = function()
      if api.nvim_win_is_valid(win) then
        for name, value in pairs(original) do
          vim.wo[win][name] = value
        end
      end
    end,
  })
  api.nvim_create_autocmd({ "VimResized", "WinResized" }, {
    group = group,
    callback = function()
      if api.nvim_buf_is_valid(buf) then
        state.cursor_line = api.nvim_win_is_valid(win) and api.nvim_win_get_buf(win) == buf and api.nvim_win_get_cursor(win)[1]
          or state.cursor_line
        render(buf, state)
      end
    end,
  })
  api.nvim_create_autocmd("BufWipeout", {
    group = group,
    buffer = buf,
    once = true,
    callback = function()
      pcall(api.nvim_del_augroup_by_id, group)
    end,
  })

  bind_keys(buf, state)
  render(buf, state)
  vim.bo[buf].filetype = "dashboard"
  return buf
end

--------------------------------------------------------------------------------
-- Startup wiring
--------------------------------------------------------------------------------

function M.setup()
  apply_highlights()
  local group = api.nvim_create_augroup("config_dashboard", { clear = true })
  api.nvim_create_autocmd("ColorScheme", { group = group, callback = apply_highlights })

  -- :Dashboard → current directory as a project; :Dashboard! → project picker home.
  api.nvim_create_user_command("Dashboard", function(opts)
    M.open(not opts.bang and { dir = vim.fn.getcwd() } or nil)
  end, { bang = true, desc = "Open the dashboard (! for recent projects)" })

  api.nvim_create_autocmd("VimEnter", {
    group = group,
    once = true,
    callback = function()
      if vim.g.started_with_stdin then
        return
      end
      -- A terminal `nvim` runs its server as `nvim --embed`, so that flag alone is
      -- still a bare launch; any other flag (-c, +cmd, --headless, -u) is explicit.
      local flags = vim.tbl_filter(function(arg)
        return arg ~= "--embed"
      end, vim.list_slice(vim.v.argv, 2))
      local bare = vim.fn.argc() == 0 and #flags == 0
      local directory = vim.fn.argc() == 1 and vim.fn.isdirectory(vim.fn.argv(0)) == 1
      if not (bare or directory) then
        return -- explicit files, +cmd, -c, headless: do exactly what was asked
      end
      local dir = directory and vim.fn.argv(0) or nil
      -- Let netrw finish its own VimEnter work first, then take over its window.
      vim.schedule(function()
        M.open(dir and { dir = dir } or nil)
      end)
    end,
  })
end

return M
