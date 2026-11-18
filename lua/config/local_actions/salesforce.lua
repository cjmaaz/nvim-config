--------------------------------------------------------------------------------
-- Salesforce localleader provider — guarded cloud actions for project buffers.
--------------------------------------------------------------------------------

local M = {}

local uv = vim.uv or vim.loop
local content_metadata_roots = {
  aura = true,
  components = true,
  lwc = true,
  pages = true,
  staticresources = true,
}
local package_cache = {}

function M.is_apex_buffer(context)
  local extension = context.path and context.path:match("%.([^./\\]+)$")
  return extension == "cls" or extension == "apex" or context.filetype == "apex" or context.filetype == "apexcode"
end

local function canonical_path(path)
  path = vim.fs.normalize(path)
  local real = uv.fs_realpath(path)
  if real then
    return vim.fs.normalize(real)
  end
  local parent = uv.fs_realpath(vim.fs.dirname(path))
  return parent and vim.fs.joinpath(parent, vim.fs.basename(path)) or path
end

local function package_roots(root)
  root = canonical_path(root)
  local project_file = vim.fs.joinpath(root, "sfdx-project.json")
  local stat = uv.fs_stat(project_file)
  local cached = package_cache[root]
  local stamp = stat and string.format("%s:%s", stat.mtime.sec, stat.mtime.nsec) or "missing"
  if cached and cached.stamp == stamp then
    return cached.roots
  end

  local roots = {}
  local ok, lines = pcall(vim.fn.readfile, project_file)
  local decoded_ok, project = pcall(vim.json.decode, ok and table.concat(lines, "\n") or "")
  if decoded_ok and type(project) == "table" then
    for _, entry in ipairs(project.packageDirectories or {}) do
      if type(entry.path) == "string" and entry.path ~= "" then
        roots[#roots + 1] = canonical_path(vim.fs.joinpath(root, entry.path))
      end
    end
  end
  package_cache[root] = { roots = roots, stamp = stamp }
  return roots
end

local function source_relative(path, root)
  path = canonical_path(path)
  root = canonical_path(root)
  local best
  for _, package_root in ipairs(package_roots(root)) do
    local relative = vim.fs.relpath(package_root, path)
    if relative and relative ~= ".." and not relative:match("^%.%.[/\\]") then
      relative = relative:gsub("\\", "/")
      if not best or #relative < #best then
        best = relative
      end
    end
  end
  return best and best:gsub("^main/default/", "") or nil, best and best:match("^main/default/") ~= nil
end

local function is_metadata_buffer(context, root)
  if not context.path or not root then
    return false
  end
  local relative, source_tree = source_relative(context.path, root)
  local metadata_root = relative and relative:match("^([^/]+)/")
  if not metadata_root or relative:match("^%.") or relative:find("/%.") then
    return false
  end
  if source_tree or relative:match("%-meta%.xml$") then
    return true
  end
  if metadata_root == "classes" or metadata_root == "triggers" then
    return M.is_apex_buffer(context)
  end
  return content_metadata_roots[metadata_root] == true
end

function M.new(deps)
  local function sf_method(bufnr, method)
    return function(invocation)
      local origin = invocation and invocation.bufnr or bufnr
      deps.guarded_load(function(ctx)
        deps.actions()[method](ctx)
      end, origin)
    end
  end

  return {
    id = "salesforce",
    label = "Salesforce",
    priority = 80,
    resolve = function(context)
      local root = deps.salesforce_root(context.bufnr)
      if not root then
        return nil
      end

      local apex = M.is_apex_buffer(context)
      local metadata = is_metadata_buffer(context, root)
      if not apex and not metadata and context.filetype ~= "soql" then
        return nil
      end

      local bufnr = context.bufnr
      local actions = {
        {
          id = "org-browser",
          label = "Open Org Browser",
          run = function(invocation)
            deps.guarded_load(function(ctx)
              if ctx and vim.api.nvim_buf_is_valid(ctx.bufnr) then
                vim.api.nvim_buf_call(ctx.bufnr, function()
                  vim.cmd("Neotree sf_org toggle left")
                end)
              end
            end, invocation and invocation.bufnr or bufnr)
          end,
        },
        {
          id = "metadata-browser",
          label = "Open metadata/package.xml browser",
          run = function(invocation)
            deps.guarded_load(function(ctx)
              if ctx and vim.api.nvim_buf_is_valid(ctx.bufnr) then
                vim.api.nvim_buf_call(ctx.bufnr, function()
                  require("config.salesforce.browser").open()
                end)
              end
            end, invocation and invocation.bufnr or bufnr)
          end,
        },
        {
          id = "open-org",
          label = "Open target org in browser",
          run = sf_method(bufnr, "open_org"),
        },
        {
          id = "cancel",
          label = "Cancel active Salesforce actions",
          run = function()
            deps.cancel()
          end,
        },
      }

      if metadata then
        vim.list_extend(actions, {
          {
            id = "retrieve-current",
            label = "Retrieve current metadata",
            run = sf_method(bufnr, "retrieve"),
          },
          {
            id = "deploy-current",
            label = "Save and deploy current metadata",
            desc = "Salesforce: save and deploy current metadata",
            slot = "build",
            run = sf_method(bufnr, "deploy"),
          },
          {
            id = "diff-current",
            label = "Diff current metadata with org",
            run = sf_method(bufnr, "diff"),
          },
          {
            id = "open-current",
            label = "Open current metadata in org",
            run = sf_method(bufnr, "open_current"),
          },
        })
      end

      if apex then
        actions[#actions + 1] = {
          id = "run-anonymous",
          label = "Run current file anonymously",
          desc = "Salesforce: run current file anonymously",
          slot = "run",
          run = sf_method(bufnr, "run_anonymous"),
        }
      end

      local relative = apex and context.path and source_relative(context.path, root)
      if relative and relative:match("^classes/") then
        actions[#actions + 1] = {
          id = "test-current",
          label = "Run Apex test under cursor",
          desc = "Salesforce: test under cursor",
          slot = "test",
          run = sf_method(bufnr, "run_current_test"),
        }
        actions[#actions + 1] = {
          id = "test-current-coverage",
          label = "Run Apex test under cursor with coverage",
          run = function(invocation)
            local origin = invocation and invocation.bufnr or bufnr
            deps.guarded_load(function(ctx)
              deps.actions().run_current_test(ctx, true)
            end, origin)
          end,
        }
      end

      return {
        label = "Salesforce",
        root = root,
        actions = actions,
      }
    end,
  }
end

M._test = {
  canonical_path = canonical_path,
  is_metadata_buffer = is_metadata_buffer,
  package_roots = package_roots,
  source_relative = source_relative,
}

return M
