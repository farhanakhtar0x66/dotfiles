-- snacks (explorer, picker, terminal, dashboard), icons, statusline, tabs, which-key, breadcrumbs
local function oc_toggle() require("config.opencode").toggle() end
return {
  {
    "folke/snacks.nvim",
    priority = 1000,
    lazy = false,
    opts = {
      animate = { enabled = false }, scroll = { enabled = false },
      bigfile = { enabled = true }, quickfile = { enabled = true }, input = { enabled = true },
      notifier = { enabled = true, timeout = 2500, style = "compact" },
      indent = { enabled = true, animate = { enabled = false } },
      explorer = { enabled = true, replace_netrw = true },
      terminal = { win = { border = "rounded" } },
      picker = {
        enabled = true,
        layout = { preset = "telescope" },
        icons = { tree = { vertical = "│ ", middle = "├╴", last = "└╴" } },
        sources = {
          explorer = {
            hidden = true, git_status = true, diagnostics = true,
            layout = { preview = false, hidden = { "input" }, layout = {   -- just the tree; `/` filters
              backdrop = false, width = 34, min_width = 34, height = 0, position = "left", border = "none", box = "vertical",
              { win = "input", height = 1, border = "rounded", title = " Filter ", title_pos = "center" },
              { win = "list", border = "none" },
            } },
            win = { list = { keys = { ["/"] = "toggle_input" } },
              input = { keys = { ["<Esc>"] = { "toggle_input", mode = { "n", "i" } } } } },
          },
        },
        win = { input = { keys = { ["<a-o>"] = { "opencode_send", mode = { "n", "i" } } } } },
        actions = {
          opencode_send = function(picker)
            local items = vim.tbl_map(function(it)
              return it.file and require("opencode").format({ path = it.file, from = it.pos, to = it.end_pos }) or it.text
            end, picker:selected({ fallback = true }))
            require("opencode").prompt(table.concat(items, ", ") .. " ")
          end,
        },
      },
      dashboard = {
        preset = {
          header = table.concat({
            "███╗   ██╗██╗   ██╗██╗███╗   ███╗", "████╗  ██║██║   ██║██║████╗ ████║",
            "██╔██╗ ██║██║   ██║██║██╔████╔██║", "██║╚██╗██║╚██╗ ██╔╝██║██║╚██╔╝██║",
            "██║ ╚████║ ╚████╔╝ ██║██║ ╚═╝ ██║", "╚═╝  ╚═══╝  ╚═══╝  ╚═╝╚═╝     ╚═╝",
          }, "\n"),
          keys = {
            { icon = "\u{f15b} ", key = "e", desc = "New file", action = ":ene | startinsert" },
            { icon = "\u{f002} ", key = "f", desc = "Find file", action = ":lua Snacks.picker.files()" },
            { icon = "\u{f0c5} ", key = "s", desc = "Search text", action = ":lua Snacks.picker.grep()" },
            { icon = "\u{f1da} ", key = "r", desc = "Recent files", action = ":lua Snacks.picker.recent()" },
            { icon = "\u{f07b} ", key = "x", desc = "Explorer", action = ":lua Snacks.explorer()" },
            { icon = "\u{f06a9} ", key = "o", desc = "OpenCode", action = oc_toggle },
            { icon = "\u{f11c} ", key = "?", desc = "All keymaps", action = ":lua Snacks.picker.keymaps()" },
            { icon = "\u{f013} ", key = "c", desc = "Config", action = ":lua Snacks.picker.files({ cwd = vim.fn.stdpath('config') })" },
            { icon = "\u{f0e7} ", key = "l", desc = "Lazy", action = ":Lazy" },
            { icon = "\u{f426} ", key = "q", desc = "Quit", action = ":qa" },
          },
        },
        sections = { { section = "header" }, { section = "keys", gap = 1, padding = 1 }, { section = "startup" } },
      },
    },
    keys = {
      { "<leader><space>", function() Snacks.picker.smart() end, desc = "Smart find" },
      { "<leader>ff", function() Snacks.picker.files() end, desc = "Files" },
      { "<leader>fs", function() Snacks.picker.grep() end, desc = "Grep" },
      { "<leader>fg", function() Snacks.picker.grep() end, desc = "Grep" },
      { "<leader>fw", function() Snacks.picker.grep_word() end, desc = "Grep word", mode = { "n", "x" } },
      { "<leader>fb", function() Snacks.picker.buffers() end, desc = "Buffers" },
      { "<leader>fr", function() Snacks.picker.recent() end, desc = "Recent" },
      { "<leader>fh", function() Snacks.picker.help() end, desc = "Help" },
      { "<leader>fk", function() Snacks.picker.keymaps() end, desc = "Keymaps" },
      { "<leader>fd", function() Snacks.picker.diagnostics() end, desc = "Diagnostics" },
      { "<leader>f/", function() Snacks.picker.resume() end, desc = "Resume picker" },
      { "<leader>ss", function() Snacks.picker.lsp_symbols() end, desc = "Symbols" },
      { "<leader>sS", function() Snacks.picker.lsp_workspace_symbols() end, desc = "Workspace symbols" },
      { "<leader>e", function() Snacks.explorer() end, desc = "Explorer" },
      { "<leader>ee", function() Snacks.explorer() end, desc = "Explorer" },
      { "<leader>ec", function() Snacks.picker.files({ cwd = vim.fn.stdpath("config") }) end, desc = "Edit config" },
      { "<c-/>", function() Snacks.terminal() end, desc = "Terminal", mode = { "n", "t" } },
      { "<c-_>", function() Snacks.terminal() end, desc = "Terminal", mode = { "n", "t" } },
      { "<leader>lg", function() Snacks.lazygit() end, desc = "Lazygit" },
      { "<leader>gl", function() Snacks.picker.git_log() end, desc = "Git log" },
      { "<leader>gs", function() Snacks.picker.git_status() end, desc = "Git status" },
      { "<leader>un", function() Snacks.notifier.hide() end, desc = "Dismiss notifications" },
    },
  },

  {
    "nvim-mini/mini.icons",
    opts = {},
    init = function()
      package.preload["nvim-web-devicons"] = function()
        require("mini.icons").mock_nvim_web_devicons()
        return package.loaded["nvim-web-devicons"]
      end
    end,
  },

  {
    "nvim-lualine/lualine.nvim",
    event = "VeryLazy",
    opts = function()
      local c, L, R = _G.zacess, "\u{e0b6}", "\u{e0b4}"
      local pill = function(bg) return { a = { fg = c.black, bg = bg, gui = "bold" }, b = { fg = c.fg, bg = c.surface2 }, c = { fg = c.muted, bg = "NONE" } } end
      return {
        options = {
          theme = { normal = pill(c.yellow), insert = pill(c.green), visual = pill(c.magenta), replace = pill(c.red),
            command = pill(c.blue), terminal = pill(c.cyan),
            inactive = { a = { fg = c.muted, bg = "NONE" }, b = { fg = c.muted, bg = "NONE" }, c = { fg = c.dim, bg = "NONE" } } },
          globalstatus = true, component_separators = "", section_separators = { left = R, right = L },
          disabled_filetypes = { statusline = { "snacks_dashboard" } },
        },
        sections = {
          lualine_a = { { "mode", separator = { left = L, right = R } } },
          lualine_b = { { "branch", icon = "\u{f418}" }, { "diff", symbols = { added = "+", modified = "~", removed = "-" } } },
          lualine_c = {
            { "diagnostics", symbols = { error = "\u{f057} ", warn = "\u{f071} ", info = "\u{f05a} ", hint = "\u{f0eb} " } },
            { "filename", path = 1, symbols = { modified = " \u{f111}", readonly = " \u{f023}" }, fmt = function(n)
              if vim.bo.buftype ~= "terminal" then return n end
              return n:match("opencode") and "\u{f06a9} OpenCode" or "\u{f120} Terminal"
            end },
          },
          lualine_x = {
            { function()
                local n = vim.tbl_map(function(cl) return cl.name end, vim.lsp.get_clients({ bufnr = 0 }))
                return #n > 0 and ("\u{f085} " .. table.concat(n, " ")) or ""
              end, color = { fg = c.blue } },
            { "filetype", cond = function() return vim.bo.buftype == "" end },
          },
          lualine_y = { "progress" },
          lualine_z = { { "location", separator = { left = L, right = R } } },
        },
        extensions = { "oil", "lazy", "man" },
      }
    end,
  },

  {
    "akinsho/bufferline.nvim",
    event = "VeryLazy",
    keys = {
      { "<leader>bp", "<cmd>BufferLineTogglePin<cr>", desc = "Pin buffer" },
      { "<leader>bo", "<cmd>BufferLineCloseOthers<cr>", desc = "Close other buffers" },
      { "<leader>bb", "<cmd>BufferLinePick<cr>", desc = "Pick buffer" },
      { "[b", "<cmd>BufferLineCyclePrev<cr>", desc = "Prev buffer" },
      { "]b", "<cmd>BufferLineCycleNext<cr>", desc = "Next buffer" },
    },
    opts = function()
      local c, sel = _G.zacess, { fg = "#000000", bg = "#f5c400", bold = true, italic = false }
      return {
        options = {
          style_preset = { require("bufferline").style_preset.no_italic },
          separator_style = { "", "" }, indicator = { style = "none" },
          show_buffer_close_icons = false, show_close_icon = false, always_show_bufferline = true,
          diagnostics = "nvim_lsp", close_command = function(n) Snacks.bufdelete(n) end,
          offsets = {
            { filetype = "snacks_terminal", text = "\u{f06a9}  OpenCode", highlight = "BufferLineOffsetOpencode", separator = true },
            { filetype = "snacks_layout_box", text = "\u{f07b}  Explorer", highlight = "BufferLineOffsetExplorer", separator = true },
          },
        },
        highlights = {
          fill = { bg = "NONE" }, background = { fg = c.comment, bg = "NONE" }, buffer_visible = { fg = c.muted, bg = "NONE" },
          buffer_selected = sel, modified_selected = sel, duplicate_selected = sel, diagnostic_selected = sel,
          error_selected = sel, warning_selected = sel, error_diagnostic_selected = sel, warning_diagnostic_selected = sel,
          modified = { fg = c.yellow, bg = "NONE" }, offset_separator = { fg = c.line, bg = "NONE" },
        },
      }
    end,
  },

  {
    "folke/which-key.nvim",
    event = "VeryLazy",
    keys = { { "<leader>?", function() require("which-key").show({ global = false }) end, desc = "Keys for this buffer" } },
    opts = {
      preset = "helix", delay = 300, win = { border = "rounded" },
      spec = {
        { "<leader>a", group = "AI · OpenCode", icon = { icon = "\u{f06a9}", color = "purple" }, mode = { "n", "x" } },
        { "<leader>b", group = "Buffers" }, { "<leader>c", group = "Code", mode = { "n", "x" } },
        { "<leader>f", group = "Find" }, { "<leader>g", group = "Git" }, { "<leader>h", group = "Git hunks", mode = { "n", "x" } },
        { "<leader>p", group = "Competitive programming" }, { "<leader>s", group = "Splits · symbols" },
        { "<leader>u", group = "UI" }, { "<leader>x", group = "Diagnostics" }, { "<leader>i", group = "Inlay hints" },
      },
    },
  },

  {
    "Bekaboo/dropbar.nvim",
    event = { "BufReadPost", "BufNewFile" },
    keys = { { "<leader>;", function() require("dropbar.api").pick() end, desc = "Pick breadcrumb" } },
    opts = { bar = { enable = function(buf, win)
      return vim.api.nvim_win_get_config(win).relative == "" and vim.bo[buf].buftype == ""
        and vim.api.nvim_buf_get_name(buf) ~= "" and not vim.wo[win].diff
    end } },
  },
}
