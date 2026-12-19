-- opencode.nvim: prompts with editor context, diff review. Loads on first key press.
local oc = function() return require("config.opencode") end
local function in_diff(keys)
  return function()
    if vim.wo.diff then vim.api.nvim_feedkeys(vim.keycode(keys), "m", false)
    else vim.notify("No OpenCode edit under review") end
  end
end
return {
  "nickjvandyke/opencode.nvim",
  dependencies = { "folke/snacks.nvim" },
  keys = {
    { "<leader>ao", function() oc().toggle() end, desc = "Toggle panel" },
    { "<M-o>", function() oc().toggle() end, mode = { "n", "t", "i" }, desc = "OpenCode panel" },
    { "<C-.>", function() oc().toggle() end, mode = { "n", "t", "i" }, desc = "OpenCode panel" },
    { "<leader>ak", function() require("opencode").ask("@this: ", { submit = true }) end, mode = { "n", "x" }, desc = "Ask about this" },
    { "<leader>as", function() return require("opencode").operator("@this") end, mode = { "n", "x" }, expr = true, desc = "Send selection / range" },
    { "<leader>al", function() return require("opencode").operator("@this") .. "_" end, expr = true, desc = "Send line" },
    { "<leader>ax", function() require("opencode").select() end, mode = { "n", "x" }, desc = "Actions & prompts" },
    { "<leader>aa", in_diff("da"), desc = "Accept proposed edit" },
    { "<leader>ad", in_diff("dr"), desc = "Reject proposed edit" },
  },
  init = function()
    vim.g.opencode_opts = { server = { start = function() require("config.opencode").open(false) end } }
  end,
  config = function()
    vim.api.nvim_create_autocmd("User", { pattern = "OpencodeEvent:*", callback = function(a)
      local t = a.data.event.type
      if t == "session.idle" or t == "file.edited" then vim.cmd.checktime() end
    end })
  end,
}
