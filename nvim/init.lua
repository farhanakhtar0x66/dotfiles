-- Neovim: fast IDE for Rust · Zig · C · C++ · Python, CP and OpenCode. Target < 50ms.
vim.loader.enable()
vim.g.mapleader, vim.g.maplocalleader = " ", " "
require("config.options")
require("config.keymaps")
require("config.autocmds")
require("config.lazy")
vim.cmd.colorscheme("zacess")
