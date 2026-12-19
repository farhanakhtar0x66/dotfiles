local path = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not vim.uv.fs_stat(path) then
  vim.fn.system({ "git", "clone", "--filter=blob:none", "--branch=stable", "https://github.com/folke/lazy.nvim.git", path })
end
vim.opt.rtp:prepend(path)
require("lazy").setup({
  spec = { { import = "plugins" } },
  defaults = { lazy = true },
  install = { colorscheme = { "zacess" } },
  checker = { enabled = false },
  change_detection = { notify = false },
  rocks = { enabled = false },
  ui = { border = "rounded", backdrop = 100 },
  performance = { rtp = { disabled_plugins = { "gzip", "matchit", "netrwPlugin", "rplugin", "tarPlugin",
    "tohtml", "tutor", "zipPlugin", "osc52", "spellfile" } } },
})
