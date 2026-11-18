describe("diagnostic sign toggle", function()
  local original_config, original_notify, bufnr, diagnostic_ns, git_ns

  before_each(function()
    original_config = vim.deepcopy(vim.diagnostic.config())
    original_notify = vim.notify
    vim.notify = function() end
    dofile("lua/config/keymaps.lua")
    bufnr = vim.api.nvim_create_buf(true, false)
    vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "example" })
    diagnostic_ns = vim.api.nvim_create_namespace("test_diagnostic_sign_toggle")
    git_ns = vim.api.nvim_create_namespace("test_git_sign_toggle")
  end)

  after_each(function()
    vim.diagnostic.reset(diagnostic_ns)
    vim.api.nvim_buf_delete(bufnr, { force = true })
    vim.diagnostic.config(original_config)
    vim.notify = original_notify
  end)

  it("hides only diagnostic signs and restores custom glyphs across repeated toggles", function()
    local signs = { text = { [vim.diagnostic.severity.ERROR] = "E" }, priority = 17 }
    vim.diagnostic.config({ signs = signs })
    vim.diagnostic.set(diagnostic_ns, bufnr, {
      { lnum = 0, col = 0, message = "example error", severity = vim.diagnostic.severity.ERROR },
    })
    local git_mark = vim.api.nvim_buf_set_extmark(bufnr, git_ns, 0, 0, { sign_text = "+", sign_hl_group = "Added" })
    local before = vim.deepcopy(vim.diagnostic.config())
    local signcolumn = vim.wo.signcolumn
    local toggle = vim.fn.maparg("<leader>ts", "n", false, true).callback
    assert.is_function(toggle)

    for _ = 1, 2 do
      toggle()
      local hidden = vim.diagnostic.config()
      assert.is_false(hidden.signs)
      for _, channel in ipairs({ "virtual_text", "virtual_lines", "underline", "float" }) do
        assert.are.same(before[channel], hidden[channel])
      end
      assert.are.equal(signcolumn, vim.wo.signcolumn)
      assert.are.equal(1, #vim.diagnostic.get(bufnr))
      assert.are.same({ 0, 0 }, vim.api.nvim_buf_get_extmark_by_id(bufnr, git_ns, git_mark, {}))
      toggle()
      assert.are.same(signs, vim.diagnostic.config().signs)
    end
  end)
end)
