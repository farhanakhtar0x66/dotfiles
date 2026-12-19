local o = vim.opt
o.number, o.relativenumber, o.signcolumn = true, true, "yes"
o.cursorline, o.cursorlineopt = true, "number"
o.termguicolors, o.showmode, o.laststatus, o.cmdheight = true, false, 3, 1
o.winborder, o.pumheight = "rounded", 12
o.scrolloff, o.sidescrolloff, o.wrap, o.linebreak = 8, 8, false, true
o.splitright, o.splitbelow, o.splitkeep = true, true, "screen"
o.mouse, o.confirm, o.undofile, o.swapfile = "a", true, true, false
o.updatetime, o.timeoutlen = 200, 300
o.ignorecase, o.smartcase, o.inccommand = true, true, "split"
o.expandtab, o.shiftwidth, o.tabstop, o.softtabstop, o.smartindent = true, 4, 4, 4, true
o.list, o.listchars = true, { tab = "» ", trail = "·", nbsp = "␣" }
o.fillchars = { eob = " ", diff = "╱" }
o.shortmess:append({ I = true, c = true, W = true })
o.diffopt:append({ "algorithm:histogram", "linematch:60", "indent-heuristic" })
o.autoread = true                                   -- pick up edits made by OpenCode / git
vim.g.zig_fmt_autosave = 0                          -- conform formats zig
vim.env.PATH = vim.fn.stdpath("data") .. "/mason/bin:" .. vim.env.PATH
vim.schedule(function() o.clipboard = "unnamedplus" end)
