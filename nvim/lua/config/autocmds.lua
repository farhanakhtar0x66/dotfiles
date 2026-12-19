local au, group = vim.api.nvim_create_autocmd, vim.api.nvim_create_augroup("user", { clear = true })

au({ "FocusGained", "BufEnter", "CursorHold", "TermClose", "TermLeave" }, { group = group,
  callback = function() if vim.o.buftype ~= "nofile" and vim.fn.mode() ~= "c" then vim.cmd.checktime() end end })
au("TextYankPost", { group = group, callback = function() vim.hl.on_yank({ timeout = 150 }) end })
au("BufReadPost", { group = group, callback = function(ev)
  local m = vim.api.nvim_buf_get_mark(ev.buf, '"')
  if m[1] > 0 and m[1] <= vim.api.nvim_buf_line_count(ev.buf) then pcall(vim.api.nvim_win_set_cursor, 0, m) end
end })
au("FileType", { group = group, pattern = { "help", "man", "qf", "checkhealth" }, callback = function(ev)
  vim.bo[ev.buf].buflisted = false
  vim.keymap.set("n", "q", "<cmd>close<cr>", { buffer = ev.buf, silent = true })
end })

-- When the terminal grows, rows that fixed-height panels (explorer, OpenCode) can't take
-- go to the command line. Keep it at one row.
au("VimResized", { group = group, callback = function() vim.o.cmdheight = 1; vim.cmd("tabdo wincmd =") end })
au({ "WinResized", "WinNew", "WinClosed", "TermOpen", "UIEnter", "FocusGained" }, { group = group,
  callback = function() vim.schedule(function() if vim.o.cmdheight ~= 1 then vim.o.cmdheight = 1 end end) end })

-- OpenCode's TUI loses its layout when windows open/close beside it; a one-column width
-- nudge makes it redraw fully.
local timer
au({ "WinNew", "WinClosed", "BufWinEnter" }, { group = group, callback = function(ev)
  if vim.bo[ev.buf].buftype == "terminal" then return end
  if timer then timer:stop() end
  timer = vim.defer_fn(function()
    for _, w in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
      if vim.bo[vim.api.nvim_win_get_buf(w)].buftype == "terminal" and vim.api.nvim_win_get_config(w).relative == "" then
        local wd = vim.api.nvim_win_get_width(w)
        pcall(vim.api.nvim_win_set_width, w, wd - 1)
        vim.defer_fn(function() if vim.api.nvim_win_is_valid(w) then pcall(vim.api.nvim_win_set_width, w, wd) end end, 40)
      end
    end
  end, 120)
end })
