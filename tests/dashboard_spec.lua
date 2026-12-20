local dashboard = require("config.dashboard")

local function write(path, lines)
  vim.fn.mkdir(vim.fs.dirname(path), "p")
  vim.fn.writefile(lines or { "x" }, path)
end

local function buffer_keymap(buf, lhs)
  for _, map in ipairs(vim.api.nvim_buf_get_keymap(buf, "n")) do
    if map.lhs == lhs then
      return map.callback
    end
  end
end

local function text(buf)
  return table.concat(vim.api.nvim_buf_get_lines(buf, 0, -1, false), "\n")
end

describe("dashboard", function()
  local root, original_sessions_dir, original_oldfiles, original_cwd

  before_each(function()
    root = vim.uv.fs_realpath(vim.fn.tempname() .. "_dashboard") or (vim.fn.tempname() .. "_dashboard")
    vim.fn.mkdir(root, "p")
    root = vim.uv.fs_realpath(root)
    original_sessions_dir = dashboard.sessions_dir
    original_oldfiles = vim.v.oldfiles
    original_cwd = vim.fn.getcwd()
    dashboard.sessions_dir = function()
      return root .. "/sessions/"
    end
    vim.cmd("silent! only")
  end)

  after_each(function()
    dashboard.sessions_dir = original_sessions_dir
    vim.v.oldfiles = original_oldfiles
    vim.cmd("cd " .. vim.fn.fnameescape(original_cwd))
    vim.cmd("silent! only")
    vim.cmd("enew")
    vim.fn.delete(root, "rf")
  end)

  describe("recent projects", function()
    it("reads each session's cd line, newest first, without duplicates or missing directories", function()
      local alpha, beta = root .. "/alpha", root .. "/beta project"
      vim.fn.mkdir(alpha, "p")
      vim.fn.mkdir(beta, "p")
      local function session(name, cd, time)
        local path = root .. "/sessions/" .. name .. ".vim"
        write(path, { "let SessionLoad = 1", "cd " .. cd, "edit file" })
        vim.uv.fs_utime(path, time, time)
      end
      session("alpha", alpha, 1000)
      session("alpha-branch", alpha, 3000) -- branch variant: same project, newer
      session("beta", beta:gsub(" ", "\\ "), 2000)
      session("gone", root .. "/missing", 4000)
      write(root .. "/sessions/broken.vim", { "no cd line here" })

      local projects = dashboard.recent_projects()
      assert.are.same({ alpha, beta }, vim.tbl_map(function(project)
        return project.dir
      end, projects))
      assert.are.equal(1, #dashboard.recent_projects(1))
    end)
  end)

  describe("recent files", function()
    it("keeps readable, unique files inside the project and skips .git internals", function()
      local project = root .. "/project"
      write(project .. "/a.lua")
      write(project .. "/sub/b.lua")
      write(project .. "/.git/COMMIT_EDITMSG")
      write(root .. "/outside.lua")
      vim.v.oldfiles = {
        project .. "/a.lua",
        project .. "/.git/COMMIT_EDITMSG",
        root .. "/outside.lua",
        project .. "/missing.lua",
        project .. "/a.lua",
        project .. "/sub/b.lua",
      }
      assert.are.same({ project .. "/a.lua", project .. "/sub/b.lua" }, dashboard.recent_files(project, 9))
      assert.are.same({ project .. "/a.lua" }, dashboard.recent_files(project, 1))
    end)
  end)

  describe("project view", function()
    local project, buf

    before_each(function()
      project = root .. "/project"
      write(project .. "/a.lua")
      write(project .. "/sub/b.lua")
      vim.v.oldfiles = { project .. "/a.lua", project .. "/sub/b.lua" }
      vim.wo.number = true
      buf = dashboard.open({ dir = project })
    end)

    it("shows the sections with every key bound", function()
      local content = text(buf)
      for _, title in ipairs({ "Search", "Recent files", "Explorer", "Projects", "Maintenance" }) do
        assert.is_truthy(content:find(title, 1, true), title)
      end
      for _, lhs in ipairs({ "/", "1", "2", "e", "p", "l", "m", "<CR>", "j", "k" }) do
        assert.is_function(buffer_keymap(buf, lhs), lhs)
      end
      assert.is_nil(buffer_keymap(buf, "3"))
      assert.are.equal("dashboard", vim.bo[buf].filetype)
      assert.are.equal(project, vim.fn.getcwd())
    end)

    it("draws every border glyph in the single border color", function()
      local ns = vim.api.nvim_create_namespace("config_dashboard")
      local checked = 0
      for index, line in ipairs(vim.api.nvim_buf_get_lines(buf, 0, -1, false)) do
        for _, glyph in ipairs({ "╭", "╰", "│" }) do
          local col = line:find(glyph, 1, true)
          if col then
            local marks = vim.api.nvim_buf_get_extmarks(buf, ns, { index - 1, col - 1 }, { index - 1, col - 1 }, { details = true })
            assert.are.equal("DashboardBorder", marks[1] and marks[1][4].hl_group, glyph .. " on line " .. index)
            checked = checked + 1
          end
        end
      end
      assert.is_true(checked > 10)
    end)

    it("opens a numbered recent file and restores normal window options", function()
      assert.is_false(vim.wo.number)
      buffer_keymap(buf, "2")()
      assert.are.equal(project .. "/sub/b.lua", vim.api.nvim_buf_get_name(0))
      assert.is_true(vim.wo.number)
    end)

    it("moves between selectable rows and opens the row under the cursor", function()
      local win = vim.api.nvim_get_current_win()
      local seen = {}
      for _ = 1, 3 do
        buffer_keymap(buf, "j")()
        local line = vim.api.nvim_buf_get_lines(buf, vim.api.nvim_win_get_cursor(win)[1] - 1, -1, false)[1]
        assert.is_truthy(line:find("%[.%]"), line)
        table.insert(seen, line)
      end
      -- Search → recent #1 → recent #2 → next section, never a border or blank line.
      assert.is_truthy(seen[1]:find("a.lua", 1, true))
      assert.is_truthy(seen[2]:find("b.lua", 1, true))
      buffer_keymap(buf, "k")()
      buffer_keymap(buf, "k")()
      buffer_keymap(buf, "<CR>")()
      assert.are.equal(project .. "/a.lua", vim.api.nvim_buf_get_name(0))
    end)
  end)

  describe("workspace view", function()
    it("lists recent projects with numeric keys and drops the empty startup buffer", function()
      local one, two = root .. "/one", root .. "/two"
      vim.fn.mkdir(one, "p")
      vim.fn.mkdir(two, "p")
      for index, dir in ipairs({ one, two }) do
        local path = root .. "/sessions/" .. index .. ".vim"
        write(path, { "cd " .. dir })
        vim.uv.fs_utime(path, 5000 - index, 5000 - index)
      end

      vim.cmd("enew")
      local startup = vim.api.nvim_get_current_buf()
      local buf = dashboard.open()

      assert.is_false(vim.api.nvim_buf_is_valid(startup))
      local content = text(buf)
      assert.is_truthy(content:find("Search projects", 1, true))
      assert.is_truthy(content:find("Recent projects", 1, true))
      assert.is_truthy(content:find("Restore last session", 1, true))
      assert.is_truthy(content:find("[1]", 1, true))
      assert.is_truthy(content:find("[2]", 1, true))
      assert.is_nil(content:find("Explorer", 1, true))

      local opened
      local original = dashboard.open_project
      dashboard.open_project = function(dir)
        opened = dir
      end
      buffer_keymap(buf, "2")()
      dashboard.open_project = original
      assert.are.equal(two, opened)
    end)

    it("shows a hint instead of numbered rows when there are no saved projects", function()
      local buf = dashboard.open()
      assert.is_truthy(text(buf):find("No saved projects yet", 1, true))
      assert.is_nil(buffer_keymap(buf, "1"))
    end)
  end)
end)
