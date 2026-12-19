-- OpenCode panel: docked left (35%), started in the current file's git root (same repo +
-- branch), with that file typed in as an @attachment once the TUI is ready.
local M, cmd = {}, "opencode"

local function file()
  local b = vim.api.nvim_get_current_buf()
  local n = vim.api.nvim_buf_get_name(b)
  return vim.bo[b].buftype == "" and n ~= "" and vim.fn.filereadable(n) == 1 and n or nil
end

local function opts(root, enter)
  return { cwd = root, win = { position = "left", width = 0.35, enter = enter, border = "none",
    wo = { winbar = "", winfixbuf = true } } }
end

local function attach(term, root, f)
  local rel = f and term and vim.fs.relpath(root, f)
  if not rel or vim.b[term.buf].oc_attached == rel then return end
  local tries = 0
  local function try()
    tries = tries + 1
    if not term:buf_valid() then return end
    for _, l in ipairs(vim.api.nvim_buf_get_lines(term.buf, 0, -1, false)) do
      if l:find("shift+tab", 1, true) then
        local ch = vim.bo[term.buf].channel
        vim.api.nvim_chan_send(ch, "@" .. rel)
        vim.defer_fn(function() pcall(vim.api.nvim_chan_send, ch, "\t ") end, 400)
        vim.b[term.buf].oc_attached = rel
        return
      end
    end
    if tries < 100 then vim.defer_fn(try, 100) end
  end
  try()
end

function M.open(enter)
  local f = file()
  local root = vim.fs.root(f or vim.fn.getcwd(), ".git") or (f and vim.fs.dirname(f)) or vim.fn.getcwd()
  local o, T = opts(root, enter ~= false), require("snacks.terminal")
  local term = T.get(cmd, vim.tbl_extend("force", o, { create = false }))
  if term and term:buf_valid() then
    if term:win_valid() then return term:hide() end
    term:show()
  else
    term = T.open(cmd, o)
  end
  attach(term, root, f)
end
M.toggle = M.open
return M
