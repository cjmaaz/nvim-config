package.loaded["config.project_context"] = dofile("lua/config/project_context.lua")
package.loaded["config.project_runner"] = dofile("lua/config/project_runner.lua")
package.loaded["config.local_actions"] = dofile("lua/config/local_actions.lua")
package.loaded["config.local_actions.salesforce"] = dofile("lua/config/local_actions/salesforce.lua")
package.loaded["config.local_actions.project"] = dofile("lua/config/local_actions/project.lua")
package.loaded["config.local_actions.soql"] = dofile("lua/config/local_actions/soql.lua")
package.loaded["config.local_actions.file"] = dofile("lua/config/local_actions/file.lua")

local local_actions = package.loaded["config.local_actions"]
local runner = package.loaded["config.project_runner"]

local created_buffers = {}
local created_roots = {}

local function write(path, lines)
  vim.fn.mkdir(vim.fs.dirname(path), "p")
  vim.fn.writefile(lines or { "" }, path)
end

local function project(files)
  local root = vim.fn.tempname()
  vim.fn.mkdir(root, "p")
  created_roots[#created_roots + 1] = root
  for path, lines in pairs(files) do
    if lines == "directory" then
      vim.fn.mkdir(vim.fs.joinpath(root, path), "p")
    else
      write(vim.fs.joinpath(root, path), lines)
    end
  end
  return root
end

local function buffer(path, filetype)
  local bufnr = vim.fn.bufadd(path)
  vim.fn.bufload(bufnr)
  vim.bo[bufnr].filetype = filetype or ""
  created_buffers[#created_buffers + 1] = bufnr
  return bufnr
end

local function mapping(bufnr, lhs)
  for _, item in ipairs(vim.api.nvim_buf_get_keymap(bufnr, "n")) do
    if item.lhs == lhs then
      return item
    end
  end
end

local function clear_providers()
  for id in pairs(local_actions._test.providers) do
    local_actions._test.providers[id] = nil
  end
end

describe("context-aware localleader", function()
  before_each(function()
    vim.g.maplocalleader = "\\"
    clear_providers()
  end)

  after_each(function()
    for _, bufnr in ipairs(created_buffers) do
      if vim.api.nvim_buf_is_valid(bufnr) then
        local_actions._test.clear_owned(bufnr)
        pcall(vim.api.nvim_buf_delete, bufnr, { force = true })
      end
    end
    for _, root in ipairs(created_roots) do
      vim.fn.delete(root, "rf")
    end
    created_buffers = {}
    created_roots = {}
    clear_providers()
  end)

  describe("project runner capabilities", function()
    it("provides run, build, and test for every supported ecosystem", function()
      local cases = {
        {
          name = "rust",
          file = "src/main.rs",
          files = {
            ["Cargo.toml"] = { "[package]", 'name = "demo"' },
            ["src/main.rs"] = { "fn main() {}" },
          },
        },
        {
          name = "node",
          file = "src/index.ts",
          files = {
            ["package.json"] = { '{"scripts":{"dev":"tsx src/index.ts","build":"tsc","test":"vitest"}}' },
            ["src/index.ts"] = { "console.log('ok')" },
          },
        },
        {
          name = "python",
          file = "src/demo.py",
          files = {
            ["pyproject.toml"] = {
              "[project.scripts]",
              'demo = "demo:main"',
              "[build-system]",
              'requires = ["hatchling"]',
            },
            ["src/demo.py"] = { "print('ok')" },
            ["tests"] = "directory",
          },
        },
        {
          name = "go",
          file = "main.go",
          files = {
            ["go.mod"] = { "module example.test/demo" },
            ["main.go"] = { "package main", "func main() {}" },
          },
        },
        {
          name = "maven",
          file = "src/main/java/App.java",
          files = {
            ["pom.xml"] = { "<project></project>" },
            ["src/main/java/App.java"] = { "class App {}" },
          },
        },
        {
          name = "flutter",
          file = "lib/main.dart",
          files = {
            ["pubspec.yaml"] = { "name: demo" },
            ["lib/main.dart"] = { "void main() {}" },
            ["android"] = "directory",
          },
        },
        {
          name = "cmake",
          file = "src/main.cpp",
          files = {
            ["CMakeLists.txt"] = { "add_custom_target(run_exe)" },
            ["src/main.cpp"] = { "int main() {}" },
          },
        },
      }

      for _, case in ipairs(cases) do
        local root = project(case.files)
        local actions = runner.get_actions(buffer(vim.fs.joinpath(root, case.file)))
        local kinds = {}
        for _, action in ipairs(actions) do
          kinds[action.kind] = true
        end
        assert.is_true(kinds.run, case.name .. " run")
        assert.is_true(kinds.build, case.name .. " build")
        assert.is_true(kinds.test, case.name .. " test")
      end
    end)

    it("uses nearest roots and retains same-root ecosystems", function()
      local outer = project({
        ["package.json"] = { '{"scripts":{"build":"tsc"}}' },
        ["nested/Cargo.toml"] = { "[package]", 'name = "nested"' },
        ["nested/src/main.rs"] = { "fn main() {}" },
      })
      local nested = buffer(vim.fs.joinpath(outer, "nested/src/main.rs"))
      local detected = runner.detect(nested)
      assert.are.equal(1, #detected)
      assert.are.equal("rust", detected[1].id)

      local shared = project({
        ["Cargo.toml"] = { "[package]", 'name = "shared"' },
        ["package.json"] = { '{"scripts":{"build":"tsc"}}' },
        ["src/main.rs"] = { "fn main() {}" },
      })
      local shared_buf = buffer(vim.fs.joinpath(shared, "src/main.rs"))
      local ids = {}
      for _, item in ipairs(runner.detect(shared_buf)) do
        ids[item.id] = true
      end
      assert.is_true(ids.rust)
      assert.is_true(ids.node)
    end)

    it("uses CMake dev preset paths instead of hard-coded build directories", function()
      local root = project({
        ["CMakeLists.txt"] = { "add_custom_target(run_exe)" },
        ["CMakePresets.json"] = {
          "{",
          '  "version": 6,',
          '  "configurePresets": [',
          '    { "name": "base", "hidden": true, "environment": { "BUILD_ROOT": "${sourceDir}/out" },',
          '      "binaryDir": "$env{BUILD_ROOT}/${presetName}" },',
          '    { "name": "dev", "inherits": "base", "generator": "Ninja" }',
          "  ]",
          "}",
        },
      })

      local preset = runner._test.cmake_dev_preset(root)
      assert.are.equal(vim.fs.joinpath(root, "out", "dev"), preset.binary_dir)
      assert.is_false(preset.build)
      local steps = runner._test.cmake_steps(root)
      assert.are.same({ "cmake", "--preset=dev" }, steps[1].args)
      assert.are.same({ "cmake", "--build", vim.fs.joinpath(root, "out", "dev") }, steps[2].args)

      local actions = runner._test.cmake_actions(root)
      for _, action in ipairs(actions) do
        for _, step in ipairs(action.steps) do
          if step.args[1] == "cmake" and step.args[2] == "--build" then
            assert.is_false(vim.tbl_contains(step.args, "build"))
          elseif step.args[1] == "ctest" then
            assert.are.equal(vim.fs.joinpath(root, "out", "dev"), step.args[3])
          end
        end
      end
    end)

    it("lets named CMake build and test presets resolve their own directories", function()
      local root = project({
        ["CMakeLists.txt"] = { "project(demo)" },
        ["CMakePresets.json"] = {
          vim.json.encode({
            version = 6,
            configurePresets = { { name = "dev", binaryDir = "${sourceDir}/custom" } },
            buildPresets = { { name = "dev", configurePreset = "dev" } },
            testPresets = { { name = "dev", configurePreset = "dev" } },
          }),
        },
      })
      local actions = runner._test.cmake_actions(root)
      local build, test
      for _, action in ipairs(actions) do
        build = action.kind == "build" and action or build
        test = action.kind == "test" and action or test
      end
      assert.are.same({ "cmake", "--build", "--preset=dev" }, build.steps[2].args)
      assert.are.same({ "ctest", "--preset=dev", "--output-on-failure" }, test.steps[#test.steps].args)
    end)

    it("supports versioned CMake include and fileDir semantics", function()
      local root = project({
        ["CMakeLists.txt"] = { "project(demo)" },
        ["presets/base.json"] = {
          vim.json.encode({
            version = 7,
            configurePresets = {
              { name = "base", hidden = true, binaryDir = "${fileDir}/out" },
            },
          }),
        },
        ["CMakePresets.json"] = {
          vim.json.encode({
            version = 7,
            include = { "$penv{NVIM_CMAKE_PRESET_DIR}/base.json" },
            configurePresets = { { name = "dev", inherits = "base" } },
          }),
        },
      })
      local previous = vim.env.NVIM_CMAKE_PRESET_DIR
      vim.env.NVIM_CMAKE_PRESET_DIR = vim.fs.joinpath(root, "presets")
      assert.are.equal(vim.fs.joinpath(root, "out"), runner._test.cmake_dev_preset(root).binary_dir)

      vim.fn.writefile({
        vim.json.encode({
          version = 6,
          configurePresets = { { name = "dev" } },
        }),
      }, vim.fs.joinpath(root, "CMakePresets.json"))
      assert.are.equal(vim.fs.normalize(root), runner._test.cmake_dev_preset(root).binary_dir)
      vim.env.NVIM_CMAKE_PRESET_DIR = previous
    end)

    it("detects projects for named files before their first write", function()
      local root = project({
        ["Cargo.toml"] = { "[package]", 'name = "new-file"' },
        ["src"] = "directory",
      })
      local bufnr = vim.api.nvim_create_buf(true, false)
      vim.api.nvim_buf_set_name(bufnr, vim.fs.joinpath(root, "src/new.rs"))
      vim.bo[bufnr].filetype = "rust"
      created_buffers[#created_buffers + 1] = bufnr
      local detected = runner.detect(bufnr)
      assert.are.equal(1, #detected)
      assert.are.equal("rust", detected[1].id)
    end)
  end)

  describe("local action reconciliation", function()
    it("merges menus while higher-priority providers own direct slots", function()
      local root = project({
        ["sfdx-project.json"] = { '{"packageDirectories":[{"path":"force-app","default":true}]}' },
        ["package.json"] = { '{"scripts":{"dev":"vite","build":"vite build","test":"vitest"}}' },
        ["force-app/main/default/lwc/demo/demo.ts"] = { "export {}" },
        ["scripts/setup.ts"] = { "export {}" },
        ["scripts/lwc/helper.ts"] = { "export {}" },
        ["scripts/Test.cls"] = { "class Test {}" },
      })
      local bufnr = buffer(vim.fs.joinpath(root, "force-app/main/default/lwc/demo/demo.ts"), "typescript")

      local_actions.register(require("config.local_actions.project"))
      local_actions.register(require("config.local_actions.salesforce").new({
        salesforce_root = function()
          return root
        end,
        guarded_load = function() end,
        sf_action = function()
          return function() end
        end,
        cancel = function() end,
      }))

      local collected = local_actions.collect(bufnr)
      assert.are.equal("Salesforce + Node / TypeScript", collected.context)
      assert.are.equal("salesforce", collected.direct["\\b"][1].provider)
      assert.are.equal("project", collected.direct["\\r"][1].provider)
      assert.are.equal("project", collected.direct["\\t"][1].provider)

      local_actions.reconcile(bufnr)
      assert.is_truthy(mapping(bufnr, "\\p"))
      assert.is_truthy(mapping(bufnr, "\\r"))
      assert.is_truthy(mapping(bufnr, "\\b"))
      assert.is_truthy(mapping(bufnr, "\\t"))

      local script_buf = buffer(vim.fs.joinpath(root, "scripts/setup.ts"), "typescript")
      local script_actions = local_actions.collect(script_buf)
      assert.are.equal("Node / TypeScript", script_actions.context)
      assert.are.equal("project", script_actions.direct["\\b"][1].provider)
      assert.is_true(require("config.local_actions.salesforce")._test.is_metadata_buffer({
        filetype = "typescript",
        path = vim.fs.joinpath(root, "force-app/main/default/lwc/demo/demo.ts"),
      }, root))
      assert.is_false(require("config.local_actions.salesforce")._test.is_metadata_buffer({
        filetype = "typescript",
        path = vim.fs.joinpath(root, "scripts/setup.ts"),
      }, root))
      assert.is_false(require("config.local_actions.salesforce")._test.is_metadata_buffer({
        filetype = "typescript",
        path = vim.fs.joinpath(root, "scripts/lwc/helper.ts"),
      }, root))
      assert.is_false(require("config.local_actions.salesforce")._test.is_metadata_buffer({
        filetype = "apex",
        path = vim.fs.joinpath(root, "scripts/Test.cls"),
      }, root))
    end)

    it("preserves foreign mappings and removes only owned stale actions", function()
      local root = project({
        ["Cargo.toml"] = { "[package]", 'name = "demo"' },
        ["src/main.rs"] = { "fn main() {}" },
      })
      local plain_root = project({ ["plain.txt"] = { "plain" } })
      local bufnr = buffer(vim.fs.joinpath(root, "src/main.rs"), "rust")
      vim.keymap.set("n", "<localleader>b", "<cmd>echo 'foreign'<cr>", {
        buffer = bufnr,
        desc = "Local: Foreign build",
      })
      local_actions.register(require("config.local_actions.project"))
      local_actions.reconcile(bufnr)
      assert.are.equal("Local: Foreign build", mapping(bufnr, "\\b").desc)
      assert.is_truthy(mapping(bufnr, "\\p"))
      assert.is_truthy(mapping(bufnr, "\\r"))

      vim.api.nvim_buf_set_name(bufnr, vim.fs.joinpath(plain_root, "plain.txt"))
      local_actions.reconcile(bufnr)
      assert.are.equal("Local: Foreign build", mapping(bufnr, "\\b").desc)
      assert.is_nil(mapping(bufnr, "\\p"))
      assert.is_nil(mapping(bufnr, "\\r"))
    end)

    it("omits direct keys for capabilities the project does not provide", function()
      local root = project({
        ["package.json"] = { '{"scripts":{"build":"vite build"}}' },
        ["src/app.ts"] = { "export {}" },
      })
      local bufnr = buffer(vim.fs.joinpath(root, "src/app.ts"), "typescript")
      local_actions.register(require("config.local_actions.project"))
      local_actions.reconcile(bufnr)
      assert.is_truthy(mapping(bufnr, "\\p"))
      assert.is_truthy(mapping(bufnr, "\\b"))
      assert.is_nil(mapping(bufnr, "\\r"))
      assert.is_nil(mapping(bufnr, "\\t"))
    end)

    it("does not install mappings in unnamed or special buffers", function()
      local unnamed = vim.api.nvim_create_buf(true, false)
      created_buffers[#created_buffers + 1] = unnamed
      local_actions.register({
        id = "always",
        priority = 1,
        resolve = function()
          return {
            label = "Always",
            actions = {
              { id = "run", label = "Run", slot = "run", run = function() end },
            },
          }
        end,
      })
      local_actions.reconcile(unnamed)
      assert.is_nil(mapping(unnamed, "\\r"))

      local special = vim.api.nvim_create_buf(true, true)
      vim.api.nvim_buf_set_name(special, "local-actions://special")
      vim.bo[special].buftype = "nofile"
      created_buffers[#created_buffers + 1] = special
      local_actions.reconcile(special)
      assert.is_nil(mapping(special, "\\r"))
    end)

    it("re-resolves actions before invocation instead of running stale callbacks", function()
      local root = project({ ["file.txt"] = { "text" } })
      local bufnr = buffer(vim.fs.joinpath(root, "file.txt"), "text")
      local active = true
      local runs = 0
      local_actions.register({
        id = "changing",
        priority = 10,
        resolve = function()
          if not active then
            return nil
          end
          return {
            label = "Changing",
            actions = {
              {
                id = "run",
                label = "Run",
                slot = "run",
                run = function()
                  runs = runs + 1
                end,
              },
            },
          }
        end,
      })
      local_actions.reconcile(bufnr)
      local_actions.invoke(bufnr, "<localleader>r")
      assert.are.equal(1, runs)

      active = false
      local_actions.invoke(bufnr, "<localleader>r")
      assert.are.equal(1, runs)
      assert.is_nil(mapping(bufnr, "\\r"))
    end)

    it("rejects a picker selection after its project root changes", function()
      local first_root = project({ ["file.txt"] = { "first" } })
      local second_root = project({ ["file.txt"] = { "second" } })
      local bufnr = buffer(vim.fs.joinpath(first_root, "file.txt"), "text")
      local current_root = first_root
      local runs = 0
      local_actions.register({
        id = "moving",
        priority = 10,
        resolve = function()
          return {
            label = "Moving",
            root = current_root,
            actions = {
              {
                id = "one",
                label = "Run one",
                slot = "run",
                run = function()
                  runs = runs + 1
                end,
              },
              {
                id = "two",
                label = "Run two",
                slot = "run",
                run = function()
                  runs = runs + 1
                end,
              },
            },
          }
        end,
      })

      local original_select = vim.ui.select
      local selected_items
      local selected_callback
      vim.ui.select = function(items, _, callback)
        selected_items = items
        selected_callback = callback
      end
      local_actions.invoke(bufnr, "<localleader>r")
      current_root = second_root
      selected_callback(selected_items[1])
      vim.ui.select = original_select
      assert.are.equal(0, runs)
    end)

    it("keeps an async picker action bound to its originating buffer", function()
      local root = project({
        ["a.txt"] = { "a" },
        ["b.txt"] = { "b" },
      })
      local a = buffer(vim.fs.joinpath(root, "a.txt"), "text")
      local b = buffer(vim.fs.joinpath(root, "b.txt"), "text")
      local invoked
      local_actions.register({
        id = "captured",
        priority = 10,
        resolve = function()
          return {
            label = "Captured",
            root = root,
            actions = {
              {
                id = "first",
                label = "First",
                run = function(context)
                  invoked = context
                end,
              },
              { id = "second", label = "Second", run = function() end },
            },
          }
        end,
      })
      local original_select = vim.ui.select
      local selected_items
      local selected_callback
      vim.ui.select = function(items, _, callback)
        selected_items = items
        selected_callback = callback
      end
      local_actions.invoke(a, "<localleader>p")
      vim.api.nvim_win_set_buf(0, b)
      selected_callback(selected_items[1])
      vim.ui.select = original_select
      assert.are.equal(a, invoked.bufnr)
      assert.are.equal(vim.fs.normalize(vim.uv.fs_realpath(vim.fs.joinpath(root, "a.txt"))), invoked.path)
    end)
  end)

  describe("file path actions", function()
    local original_setreg, original_has, original_notify, original_cwd
    local copied, notifications

    before_each(function()
      original_setreg = vim.fn.setreg
      original_has = vim.fn.has
      original_notify = vim.notify
      original_cwd = vim.fn.getcwd()
      copied = {}
      notifications = {}
      vim.fn.has = function(feature)
        return feature == "clipboard" and 1 or original_has(feature)
      end
      vim.fn.setreg = function(register, value, regtype)
        copied[#copied + 1] = { register, value, regtype }
        return 0
      end
      vim.notify = function(message, level)
        notifications[#notifications + 1] = { message = message, level = level }
      end
      local_actions.register(require("config.local_actions.file"))
    end)

    after_each(function()
      vim.fn.setreg = original_setreg
      vim.fn.has = original_has
      vim.notify = original_notify
      vim.cmd.lcd(vim.fn.fnameescape(original_cwd))
    end)

    it("copies absolute and cwd-relative paths for files without project markers", function()
      local root = project({ ["nested/file with spaces.txt"] = { "text" } })
      vim.cmd.lcd(vim.fn.fnameescape(root))
      local bufnr = buffer(vim.fs.joinpath(root, "nested/file with spaces.txt"), "text")
      local_actions.reconcile(bufnr)
      assert.is_truthy(mapping(bufnr, "\\y"))
      assert.is_truthy(mapping(bufnr, "\\Y"))
      assert.is_truthy(mapping(bufnr, "\\p"))
      local_actions.invoke(bufnr, "<localleader>y")
      local_actions.invoke(bufnr, "<localleader>Y")
      assert.are.same({ "+", "nested/file with spaces.txt", "v" }, copied[1])
      assert.are.same({ "+", vim.api.nvim_buf_get_name(bufnr), "v" }, copied[2])
    end)

    it("copies only the basename for the filename action", function()
      local root = project({ ["nested/file with spaces.txt"] = { "text" } })
      local bufnr = buffer(vim.fs.joinpath(root, "nested/file with spaces.txt"), "text")
      local_actions.reconcile(bufnr)
      assert.is_truthy(mapping(bufnr, "\\n"))
      local_actions.invoke(bufnr, "<localleader>n")
      assert.are.same({ "+", "file with spaces.txt", "v" }, copied[1])
    end)

    it("uses parent segments outside cwd and handles files not yet saved", function()
      local root = project({ ["workspace"] = "directory" })
      vim.cmd.lcd(vim.fn.fnameescape(vim.fs.joinpath(root, "workspace")))
      local bufnr = buffer(vim.fs.joinpath(root, "new file.txt"), "text")
      local_actions.invoke(bufnr, "<localleader>y")
      assert.are.same({ "+", "../new file.txt", "v" }, copied[1])
    end)

    it("uses the originating window cwd rather than the active window cwd", function()
      local root = project({
        ["one/file.txt"] = { "text" },
        ["two"] = "directory",
      })
      local win = vim.api.nvim_get_current_win()
      local old_buf = vim.api.nvim_get_current_buf()
      local bufnr = buffer(vim.fs.joinpath(root, "one/file.txt"), "text")
      vim.api.nvim_win_set_buf(win, bufnr)
      vim.cmd.lcd(vim.fn.fnameescape(vim.fs.joinpath(root, "one")))
      vim.cmd.vsplit()
      local other_win = vim.api.nvim_get_current_win()
      vim.api.nvim_win_set_buf(other_win, vim.api.nvim_create_buf(false, true))
      local other_buf = vim.api.nvim_get_current_buf()
      vim.cmd.lcd(vim.fn.fnameescape(vim.fs.joinpath(root, "two")))
      local_actions.invoke(bufnr, "<localleader>y")
      vim.api.nvim_win_close(other_win, true)
      vim.api.nvim_win_set_buf(win, old_buf)
      vim.api.nvim_buf_delete(other_buf, { force = true })
      assert.are.same({ "+", "file.txt", "v" }, copied[1])
    end)

    it("does not map paths in unnamed or special buffers", function()
      for _, special in ipairs({ false, true }) do
        local bufnr = vim.api.nvim_create_buf(true, special)
        created_buffers[#created_buffers + 1] = bufnr
        if special then
          vim.api.nvim_buf_set_name(bufnr, "file-actions://special")
        end
        local_actions.reconcile(bufnr)
        assert.is_nil(mapping(bufnr, "\\y"))
        assert.is_nil(mapping(bufnr, "\\Y"))
      end
    end)

    it("reports missing clipboard providers without claiming a successful copy", function()
      vim.fn.has = function(feature)
        return feature == "clipboard" and 0 or original_has(feature)
      end
      local root = project({ ["file.txt"] = { "text" } })
      local_actions.invoke(buffer(vim.fs.joinpath(root, "file.txt"), "text"), "<localleader>Y")
      assert.are.equal(0, #copied)
      assert.are.equal(1, #notifications)
      assert.are.equal(vim.log.levels.ERROR, notifications[1].level)
      assert.is_truthy(notifications[1].message:find("clipboard provider", 1, true))
    end)
  end)

  describe("domain providers", function()
    it("offers metadata actions across source types and packages without exposing Apex actions", function()
      local cases = {
        { path = "force-app/main/default/lwc/demo/demo.css", filetype = "css" },
        { path = "force-app/main/default/lwc/demo/demo.js-meta.xml", filetype = "xml" },
        { path = "force-app/main/default/lwc/demo/data.json", filetype = "json" },
        { path = "force-app/main/default/aura/Demo/Demo.design", filetype = "xml" },
        { path = "force-app/main/default/layouts/Account-Demo.layout-meta.xml", filetype = "xml" },
        { path = "force-app/main/default/objects/Demo__c/Demo__c.object-meta.xml", filetype = "xml" },
        { path = "force-app/main/default/objects/Demo__c/fields/Name__c.field-meta.xml", filetype = "xml" },
        { path = "force-app/main/default/flows/Demo.flow-meta.xml", filetype = "xml" },
        { path = "force-app/main/default/permissionsets/Demo.permissionset-meta.xml", filetype = "xml" },
        { path = "force-app/main/default/staticresources/demo/styles.css", filetype = "css" },
        { path = "force-app/main/default/wave/Demo.wdash", filetype = "json" },
        { path = "force-app/main/default/classes/Demo.cls-meta.xml", filetype = "xml" },
        { path = "extra/main/default/flexipages/Demo.flexipage-meta.xml", filetype = "" },
        { path = "flat/layouts/Account-Demo.layout-meta.xml", filetype = "xml" },
        { path = "flat/lwc/demo/demo.css", filetype = "css" },
      }
      local files = {
        ["sfdx-project.json"] = {
          '{"packageDirectories":[{"path":"force-app","default":true},{"path":"extra"},{"path":"flat"}]}',
        },
      }
      for _, case in ipairs(cases) do
        files[case.path] = { "metadata" }
      end
      local root = project(files)
      local calls = {}
      local_actions.register(require("config.local_actions.salesforce").new({
        salesforce_root = function()
          return root
        end,
        guarded_load = function(callback, bufnr)
          callback({ bufnr = bufnr, path = vim.api.nvim_buf_get_name(bufnr), root = root })
        end,
        actions = function()
          return {
            deploy = function(ctx)
              calls[#calls + 1] = { method = "deploy", ctx = ctx }
            end,
            retrieve = function(ctx)
              calls[#calls + 1] = { method = "retrieve", ctx = ctx }
            end,
          }
        end,
      }))
      for _, case in ipairs(cases) do
        local bufnr = buffer(vim.fs.joinpath(root, case.path), case.filetype)
        local collected = local_actions.collect(bufnr)
        assert.are.equal("Salesforce", collected.context, case.path)
        local actions = {}
        for _, action in ipairs(collected.actions) do
          actions[action.id] = action
        end
        for _, id in ipairs({ "deploy-current", "retrieve-current", "diff-current", "open-current" }) do
          assert.is_truthy(actions[id], case.path .. ": " .. id)
        end
        for _, id in ipairs({ "run-anonymous", "test-current", "test-current-coverage" }) do
          assert.is_nil(actions[id], case.path .. ": " .. id)
        end
        local_actions.reconcile(bufnr)
        assert.are.equal("Local: Salesforce: save and deploy current metadata", mapping(bufnr, "\\b").desc)
        assert.are.equal("Local: Salesforce: retrieve current metadata", mapping(bufnr, "\\R").desc)
        assert.is_nil(mapping(bufnr, "\\r"))
        assert.is_nil(mapping(bufnr, "\\t"))
        local_actions.invoke(bufnr, "<localleader>b")
        local_actions.invoke(bufnr, "<localleader>R")
        assert.are.equal("deploy", calls[#calls - 1].method)
        assert.are.equal("retrieve", calls[#calls].method)
        for _, call in ipairs({ calls[#calls - 1], calls[#calls] }) do
          assert.are.equal(bufnr, call.ctx.bufnr)
          assert.are.equal(vim.api.nvim_buf_get_name(bufnr), call.ctx.path)
        end
      end
    end)

    it("does not mistake scripts, package config, or similarly named directories for metadata", function()
      local paths = {
        "scripts/layouts/Demo.layout-meta.xml",
        "force-app/scripts/setup.ts",
        "force-app/package.json",
        "force-app/main/default/package.xml",
        "force-app/main/default/lwc/demo/.eslintrc.json",
        "force-app-other/main/default/flows/Demo.flow-meta.xml",
      }
      local files = {
        ["sfdx-project.json"] = { '{"packageDirectories":[{"path":"force-app","default":true}]}' },
      }
      for _, path in ipairs(paths) do
        files[path] = { "not metadata" }
      end
      local root = project(files)
      local_actions.register(require("config.local_actions.salesforce").new({
        salesforce_root = function()
          return root
        end,
      }))
      for _, path in ipairs(paths) do
        local bufnr = buffer(vim.fs.joinpath(root, path), "xml")
        assert.are.equal(0, #local_actions.collect(bufnr).actions, path)
      end
    end)

    it("keeps Apex menus separate from Node and scopes class actions to package sources", function()
      local root = project({
        ["sfdx-project.json"] = { '{"packageDirectories":[{"path":"force-app","default":true}]}' },
        ["package.json"] = { '{"scripts":{"dev":"vite","build":"vite build","test":"vitest"}}' },
        ["force-app/main/default/classes/Demo.cls"] = { "class Demo {}" },
        ["force-app/main/default/classes/Other.apex"] = { "class Other {}" },
        ["scripts/Demo.cls"] = { "System.debug('hello');" },
        ["scripts/demo.apex"] = { "System.debug('hello');" },
        ["force-app/main/default/triggers/Demo.trigger"] = { "trigger Demo on Account (before insert) {}" },
      })
      local invocations = {}
      local_actions.register(require("config.local_actions.project"))
      local_actions.register(require("config.local_actions.salesforce").new({
        salesforce_root = function()
          return root
        end,
        guarded_load = function(callback, bufnr)
          callback({ bufnr = bufnr })
        end,
        actions = function()
          return {
            run_anonymous = function(ctx)
              invocations[#invocations + 1] = ctx.bufnr
            end,
          }
        end,
        cancel = function() end,
      }))

      local cases = {
        { path = "force-app/main/default/classes/Demo.cls", filetype = "", class = true, metadata = true },
        { path = "force-app/main/default/classes/Other.apex", filetype = "java", class = true, metadata = true },
        { path = "scripts/Demo.cls", filetype = "apexcode" },
        { path = "scripts/demo.apex", filetype = "apex" },
        { path = "force-app/main/default/triggers/Demo.trigger", filetype = "apex", metadata = true },
      }
      for _, case in ipairs(cases) do
        local bufnr = buffer(vim.fs.joinpath(root, case.path), case.filetype)
        local collected = local_actions.collect(bufnr)
        assert.are.equal("Salesforce", collected.context, case.path)
        local ids = {}
        for _, action in ipairs(collected.actions) do
          assert.are.equal("salesforce", action.provider, case.path)
          ids[action.id] = true
        end
        assert.is_true(ids["run-anonymous"], case.path)
        for _, id in ipairs({ "deploy-current", "retrieve-current", "diff-current", "open-current" }) do
          assert.are.equal(case.metadata == true, ids[id] == true, case.path .. ": " .. id)
        end
        for _, id in ipairs({ "test-current", "test-current-coverage" }) do
          assert.are.equal(case.class == true, ids[id] == true, case.path .. ": " .. id)
        end
        local_actions.reconcile(bufnr)
        assert.is_truthy(mapping(bufnr, "\\r"))
        assert.are.equal(case.metadata == true, mapping(bufnr, "\\b") ~= nil)
        assert.are.equal(case.metadata == true, mapping(bufnr, "\\R") ~= nil)
        assert.are.equal(case.class == true, mapping(bufnr, "\\t") ~= nil)
        local_actions.invoke(bufnr, "<localleader>r")
        assert.are.equal(bufnr, invocations[#invocations])
      end
      assert.are.equal(#cases, #invocations)
    end)

    it("replaces Node mappings when a buffer becomes Apex and removes stale class actions", function()
      local root = project({
        ["sfdx-project.json"] = { '{"packageDirectories":[{"path":"force-app","default":true}]}' },
        ["package.json"] = { '{"scripts":{"dev":"vite","build":"vite build","test":"vitest"}}' },
        ["scripts/setup.ts"] = { "export {}" },
        ["force-app/main/default/classes/Demo.cls"] = { "class Demo {}" },
        ["scripts/demo.apex"] = { "System.debug('hello');" },
      })
      local_actions.register(require("config.local_actions.project"))
      local_actions.register(require("config.local_actions.salesforce").new({
        salesforce_root = function()
          return root
        end,
      }))
      local bufnr = buffer(vim.fs.joinpath(root, "scripts/setup.ts"), "typescript")
      local_actions.reconcile(bufnr)
      assert.are.equal("Node / TypeScript", vim.b[bufnr].local_actions_context)
      assert.is_truthy(mapping(bufnr, "\\b"))
      assert.is_truthy(mapping(bufnr, "\\t"))

      vim.api.nvim_buf_set_name(bufnr, vim.fs.joinpath(root, "force-app/main/default/classes/Demo.cls"))
      local_actions.reconcile(bufnr)
      assert.are.equal("Salesforce", vim.b[bufnr].local_actions_context)
      assert.are.equal("Local: Salesforce: run current file anonymously", mapping(bufnr, "\\r").desc)
      assert.are.equal("Local: Salesforce: save and deploy current metadata", mapping(bufnr, "\\b").desc)
      assert.are.equal("Local: Salesforce: test under cursor", mapping(bufnr, "\\t").desc)

      vim.api.nvim_buf_set_name(bufnr, vim.fs.joinpath(root, "scripts/demo.apex"))
      local_actions.reconcile(bufnr)
      assert.is_truthy(mapping(bufnr, "\\r"))
      assert.is_nil(mapping(bufnr, "\\b"))
      assert.is_nil(mapping(bufnr, "\\t"))

      vim.api.nvim_buf_set_name(bufnr, vim.fs.joinpath(root, "scripts/setup.ts"))
      local_actions.reconcile(bufnr)
      assert.are.equal("Node / TypeScript", vim.b[bufnr].local_actions_context)
      assert.is_truthy(mapping(bufnr, "\\b"))
      assert.is_truthy(mapping(bufnr, "\\t"))
    end)

    it("recognizes metadata below a symlinked package directory", function()
      local root = project({
        ["sfdx-project.json"] = { '{"packageDirectories":[{"path":"force-app","default":true}]}' },
        ["actual/main/default/lwc/demo/demo.ts"] = { "export {}" },
        ["actual/main/default/flows/Demo.flow-meta.xml"] = { "<Flow />" },
      })
      assert(vim.uv.fs_symlink(vim.fs.joinpath(root, "actual"), vim.fs.joinpath(root, "force-app")))
      assert.is_true(require("config.local_actions.salesforce")._test.is_metadata_buffer({
        filetype = "typescript",
        path = vim.fs.joinpath(root, "force-app/main/default/lwc/demo/demo.ts"),
      }, root))
      assert.is_true(require("config.local_actions.salesforce")._test.is_metadata_buffer({
        filetype = "xml",
        path = vim.fs.joinpath(root, "force-app/main/default/flows/Demo.flow-meta.xml"),
      }, root))
    end)

    it("maps a standalone SOQL buffer before sf.nvim has loaded", function()
      local root = project({ ["query.soql"] = { "SELECT Id FROM Account" } })
      local bufnr = buffer(vim.fs.joinpath(root, "query.soql"), "soql")
      local_actions.register(require("config.local_actions.soql"))
      local_actions.reconcile(bufnr)
      assert.are.equal("SOQL", vim.b[bufnr].local_actions_context)
      for _, lhs in ipairs({ "\\p", "\\f", "\\o", "\\r", "\\t" }) do
        assert.is_truthy(mapping(bufnr, lhs), lhs)
      end
    end)

    it("gives SOQL explicit mappings priority over project test slots", function()
      local root = project({
        ["package.json"] = { '{"scripts":{"test":"vitest"}}' },
        ["query/demo.soql"] = { "SELECT Id FROM Account" },
        ["sfdx-project.json"] = { '{"packageDirectories":[{"path":"force-app","default":true}]}' },
      })
      local bufnr = buffer(vim.fs.joinpath(root, "query/demo.soql"), "soql")
      vim.b[bufnr].soql_root = root
      vim.b[bufnr].soql_org = "unit-org"
      vim.b[bufnr].soql_cache_browser = vim.fs.joinpath(root, "sf_cache")

      local context_calls = 0
      package.loaded["config.salesforce.metadata"] = {
        get_context = function()
          context_calls = context_calls + 1
          return { root = root, org = "unit-org", paths = { browser = vim.fs.joinpath(root, "sf_cache") } }
        end,
      }
      package.loaded["config.salesforce.process"] = { run_in_term = function() end }
      package.loaded["config.salesforce.schema"] = {}
      package.loaded["config.salesforce.query"] = dofile("lua/config/salesforce/query.lua")

      local_actions.register(require("config.local_actions.project"))
      local query = package.loaded["config.salesforce.query"]
      query.setup()
      local collected = local_actions.collect(bufnr)
      assert.are.equal("soql", collected.direct["\\t"][1].provider)
      assert.are.equal("soql", collected.direct["\\r"][1].provider)
      local_actions.reconcile(bufnr)
      assert.is_truthy(mapping(bufnr, "\\f"))
      assert.is_truthy(mapping(bufnr, "\\o"))
      assert.is_truthy(mapping(bufnr, "\\r"))
      assert.is_truthy(mapping(bufnr, "\\t"))

      local loose = project({ ["loose.soql"] = { "SELECT Id FROM Contact" } })
      local loose_buf = buffer(vim.fs.joinpath(loose, "loose.soql"), "soql")
      assert.is_truthy(local_actions.collect(loose_buf).direct["\\r"])
      assert.are.equal(0, context_calls)

      query._test.open_draft({
        root = root,
        org = "unit-org",
        paths = { browser = vim.fs.joinpath(root, "sf_cache") },
      }, "Contact", { "Id" }, true)
      local draft_buf = vim.api.nvim_get_current_buf()
      created_buffers[#created_buffers + 1] = draft_buf
      assert.are.equal("soql", vim.bo[draft_buf].filetype)
      assert.is_truthy(mapping(draft_buf, "\\f"))
      assert.is_truthy(mapping(draft_buf, "\\r"))
      assert.is_nil(local_actions._test.owned[0])
      assert.is_not_nil(local_actions._test.owned[draft_buf])

      vim.bo[draft_buf].filetype = "text"
      local_actions.reconcile(draft_buf)
      assert.is_nil(mapping(draft_buf, "\\f"))
      assert.is_nil(mapping(draft_buf, "\\o"))
      assert.is_nil(mapping(draft_buf, "\\r"))

      package.loaded["config.salesforce.query"] = nil
      package.loaded["config.salesforce.metadata"] = nil
      package.loaded["config.salesforce.process"] = nil
      package.loaded["config.salesforce.schema"] = nil
    end)

    it("keeps a dynamically labelled which-key group registered", function()
      local spec = dofile("lua/plugins/which-key.lua")[1]
      local local_group
      for _, entry in ipairs(spec.opts.spec) do
        if entry[1] == "<localleader>" then
          local_group = entry
          break
        end
      end
      assert.is_not_nil(local_group)
      assert.is_nil(local_group.cond)
      vim.b.local_actions_context = "Java — Maven"
      assert.are.equal("Local · Java — Maven", local_group.group())
      vim.b.local_actions_context = nil
      assert.are.equal("Local", local_group.group())
    end)
  end)
end)
