local function copy_to_clipboard(text)
  if vim.fn.has("clipboard") ~= 1 then
    vim.notify("No system clipboard provider available. See :checkhealth vim.provider.", vim.log.levels.ERROR, {
      title = "File path",
    })
    return
  end
  if vim.fn.setreg("+", text, "v") ~= 0 then
    vim.notify("Could not copy the file path to the system clipboard.", vim.log.levels.ERROR, { title = "File path" })
    return
  end
  vim.notify("Copied " .. text, vim.log.levels.INFO, { title = "File path" })
end

local function copy_filename(invocation)
  -- Basename with extension, e.g. `AccountService.cls`.
  -- Alt: strip the extension with `vim.fn.fnamemodify(path, ":t:r")`.
  copy_to_clipboard(vim.fs.basename(invocation.path))
end

local function copy_path(invocation, relative)
  local path = invocation.path
  if relative then
    local base = vim.fn.getcwd(0)
    if invocation.win and vim.api.nvim_win_is_valid(invocation.win) then
      base = vim.api.nvim_win_call(invocation.win, function()
        return vim.fn.getcwd(0)
      end)
    end
    local prefix = ""
    local suffix = vim.fs.relpath(base, path)
    while not suffix do
      local parent = vim.fs.dirname(base)
      if not parent or parent == base then
        vim.notify("Cannot make this path relative to the working directory.", vim.log.levels.ERROR, {
          title = "File path",
        })
        return
      end
      base = parent
      prefix = prefix .. "../"
      suffix = vim.fs.relpath(base, path)
    end
    path = prefix .. suffix
  end
  copy_to_clipboard(path)
end

return {
  id = "file",
  label = "File",
  resolve = function()
    return {
      actions = {
        {
          id = "copy-relative-path",
          label = "Copy relative path",
          lhs = "<localleader>y",
          run = function(invocation)
            copy_path(invocation, true)
          end,
        },
        {
          id = "copy-absolute-path",
          label = "Copy absolute path",
          lhs = "<localleader>Y",
          run = function(invocation)
            copy_path(invocation, false)
          end,
        },
        {
          -- `n` for "name", free in localleader. Uppercase `F` is the alternate if you want a letter that won't clash with future actions.
          id = "copy-filename",
          label = "Copy filename",
          lhs = "<localleader>n",
          -- lhs = "<localleader>F", -- uppercase alternate
          run = copy_filename,
        },
      },
    }
  end,
}
