-- <leader>r: save, compile and run the current file in a floating terminal.
local M = {}
function M.run()
  vim.cmd.write()
  local file, ft = vim.api.nvim_buf_get_name(0), vim.bo.filetype
  local q, cp = vim.fn.shellescape, require("config.cp")
  local out = vim.fn.stdpath("cache") .. "/run/" .. vim.fn.fnamemodify(file, ":t:r")
  vim.fn.mkdir(vim.fs.dirname(out), "p")
  local cmd = ({
    cpp = ("%s %s %s -o %s && %s"):format(cp.cxx(), table.concat(cp.cxxflags, " "), q(file), q(out), q(out)),
    c = ("cc -std=c2x -O2 -Wall -Wextra -DLOCAL %s -o %s && %s"):format(q(file), q(out), q(out)),
    rust = vim.fs.root(0, "Cargo.toml") and "cargo run -q" or ("rustc --edition=2024 -O %s -o %s && %s"):format(q(file), q(out), q(out)),
    zig = vim.fs.root(0, "build.zig") and "zig build run" or "zig run " .. q(file),
    python = "python3 " .. q(file),
  })[ft]
  if not cmd then return vim.notify("No runner for " .. ft, vim.log.levels.WARN) end
  Snacks.terminal(cmd .. "; printf '\\n\\033[2m[exit %d · q]\\033[0m' $?", {
    cwd = vim.fs.dirname(file), auto_close = false,
    win = { position = "float", border = "rounded", width = 0.7, height = 0.7, keys = { q = "hide" },
      title = " " .. vim.fn.fnamemodify(file, ":t") .. " ", title_pos = "center" },
  })
end
return M
