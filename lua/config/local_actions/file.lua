local function copy_path(invocation, relative)
  if vim.fn.has("clipboard") ~= 1 then
    vim.notify("No system clipboard provider available. See :checkhealth vim.provider.", vim.log.levels.ERROR, {
      title = "File path",
    })
    return
  end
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
  if vim.fn.setreg("+", path, "v") ~= 0 then
    vim.notify("Could not copy the file path to the system clipboard.", vim.log.levels.ERROR, { title = "File path" })
    return
  end
  vim.notify("Copied " .. path, vim.log.levels.INFO, { title = "File path" })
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
      },
    }
  end,
}
