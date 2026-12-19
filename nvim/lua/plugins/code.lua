-- Treesitter · completion · formatting · LSP (Rust via rustaceanvim, Zig via Homebrew zls,
-- C/C++ via Homebrew llvm clangd, Python basedpyright + ruff).
local parsers = { "rust", "zig", "c", "cpp", "python", "lua", "luadoc", "vim", "vimdoc", "query",
  "markdown", "markdown_inline", "json", "toml", "yaml", "bash", "diff", "gitcommit", "regex" }
local mason_tools = { "clang-format", "basedpyright", "ruff", "rust-analyzer", "stylua", "taplo", "lua-language-server" }
local clangd = vim.fn.executable("/opt/homebrew/opt/llvm/bin/clangd") == 1 and "/opt/homebrew/opt/llvm/bin/clangd" or "clangd"

return {
  {
    "nvim-treesitter/nvim-treesitter",
    branch = "main",
    lazy = false,
    build = ":TSUpdate",
    config = function()
      require("nvim-treesitter").install(parsers)
      vim.api.nvim_create_autocmd("FileType", { callback = function(ev)
        if pcall(vim.treesitter.start, ev.buf) then
          vim.bo[ev.buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
        end
      end })
    end,
  },

  {
    "saghen/blink.cmp",
    version = "1.*",
    event = { "InsertEnter", "CmdlineEnter" },
    dependencies = { "rafamadriz/friendly-snippets" },
    opts = {
      keymap = { preset = "super-tab" },
      appearance = { nerd_font_variant = "mono" },
      completion = {
        menu = { border = "rounded", scrollbar = false },
        documentation = { auto_show = true, auto_show_delay_ms = 200, window = { border = "rounded" } },
      },
      signature = { enabled = true, window = { border = "rounded" } },
      sources = {
        default = { "lsp", "path", "snippets", "buffer" },
        per_filetype = { opencode_ask = { "lsp", "buffer" } },
        providers = { lsp = { fallbacks = {} } },
      },
      fuzzy = { implementation = "prefer_rust_with_warning" },
      cmdline = { completion = { menu = { auto_show = true } } },
    },
  },

  {
    "stevearc/conform.nvim",
    event = "BufWritePre",
    cmd = "ConformInfo",
    keys = { { "<leader>cf", function() require("conform").format({ async = true }) end, mode = { "n", "x" }, desc = "Format" } },
    opts = {
      formatters_by_ft = {
        rust = { "rustfmt" }, zig = { "zigfmt" }, c = { "clang-format" }, cpp = { "clang-format" },
        python = { "ruff_fix", "ruff_format", "ruff_organize_imports" }, lua = { "stylua" }, toml = { "taplo" },
      },
      default_format_opts = { lsp_format = "fallback" },
      format_after_save = { lsp_format = "fallback" },   -- async: never blocks :w
      notify_no_formatters = false,
    },
  },

  {
    "mason-org/mason.nvim",
    cmd = { "Mason", "MasonInstall", "MasonUpdate" },
    opts = { PATH = "skip", ui = { border = "rounded" } },   -- PATH set in options.lua
    config = function(_, opts)
      require("mason").setup(opts)
      local reg = require("mason-registry")
      reg.refresh(function()
        for _, n in ipairs(mason_tools) do
          local ok, p = pcall(reg.get_package, n)
          if ok and not p:is_installed() and not p:is_installing() then p:install() end
        end
      end)
    end,
  },

  {
    "neovim/nvim-lspconfig",
    event = { "BufReadPre", "BufNewFile" },
    dependencies = { "saghen/blink.cmp" },
    config = function()
      local sev = vim.diagnostic.severity
      vim.diagnostic.config({
        severity_sort = true,
        virtual_text = { spacing = 2, prefix = "●", source = "if_many" },
        float = { border = "rounded", source = "if_many" },
        signs = { text = { [sev.ERROR] = "\u{f057}", [sev.WARN] = "\u{f071}", [sev.INFO] = "\u{f05a}", [sev.HINT] = "\u{f0eb}" } },
      })
      vim.lsp.config("*", { capabilities = require("blink.cmp").get_lsp_capabilities() })
      vim.lsp.config("clangd", { cmd = { clangd, "--background-index", "--clang-tidy", "--header-insertion=never",
        "--completion-style=detailed", "--function-arg-placeholders=0", "--fallback-style=llvm",
        "--query-driver=/usr/bin/*,/opt/homebrew/bin/*" } })
      vim.lsp.config("basedpyright", { settings = { basedpyright = { analysis = { typeCheckingMode = "strict" } } } })
      vim.lsp.config("ruff", { on_attach = function(client) client.server_capabilities.hoverProvider = false end })
      vim.lsp.config("zls", { settings = { zls = { enable_build_on_save = true } } })
      vim.lsp.config("lua_ls", { settings = { Lua = { runtime = { version = "LuaJIT" },
        diagnostics = { globals = { "vim", "Snacks" } }, workspace = { checkThirdParty = false, library = { vim.env.VIMRUNTIME } } } } })
      vim.lsp.enable({ "clangd", "basedpyright", "ruff", "zls", "lua_ls" })

      vim.api.nvim_create_autocmd("LspAttach", { callback = function(ev)
        local client = vim.lsp.get_client_by_id(ev.data.client_id)
        local map = function(l, r, d, m) vim.keymap.set(m or "n", l, r, { buffer = ev.buf, desc = d }) end
        map("gd", function() Snacks.picker.lsp_definitions() end, "Definition")
        map("gD", vim.lsp.buf.declaration, "Declaration")
        map("gr", function() Snacks.picker.lsp_references() end, "References")
        map("gI", function() Snacks.picker.lsp_implementations() end, "Implementation")
        map("gy", function() Snacks.picker.lsp_type_definitions() end, "Type definition")
        map("<leader>ca", vim.lsp.buf.code_action, "Code action", { "n", "x" })
        map("<leader>cn", vim.lsp.buf.rename, "Rename")
        map("<leader>ih", function() vim.lsp.inlay_hint.enable(not vim.lsp.inlay_hint.is_enabled({ bufnr = ev.buf }), { bufnr = ev.buf }) end, "Toggle inlay hints")
        if client and client.name == "clangd" then map("<leader>ch", "<cmd>LspClangdSwitchSourceHeader<cr>", "Source/header") end
        if client and client:supports_method("textDocument/inlayHint") then vim.lsp.inlay_hint.enable(true, { bufnr = ev.buf }) end
      end })
    end,
  },

  {
    "mrcjkb/rustaceanvim",
    version = "*",
    lazy = false,   -- only activates for Rust buffers
    init = function()
      vim.g.rustaceanvim = { tools = { float_win_config = { border = "rounded" } }, server = {
        on_attach = function(_, buf)
          local map = function(l, r, d) vim.keymap.set("n", l, r, { buffer = buf, desc = d }) end
          local term = function(c) return function()
            vim.cmd.write()
            Snacks.terminal(c, { cwd = vim.fs.root(buf, "Cargo.toml"), auto_close = false, win = { position = "float", border = "rounded" } })
          end end
          map("<F5>", term("cargo run"), "cargo run")
          map("<leader>cx", term("cargo run"), "cargo run")
          map("<leader>ct", term("cargo test"), "cargo test")
          map("<leader>cR", function() vim.cmd.RustLsp("runnables") end, "Runnables")
          map("<leader>cm", function() vim.cmd.RustLsp("expandMacro") end, "Expand macro")
          map("<leader>ce", function() vim.cmd.RustLsp("explainError") end, "Explain error")
          map("K", function() vim.cmd.RustLsp({ "hover", "actions" }) end, "Hover actions")
        end,
        default_settings = { ["rust-analyzer"] = {
          cargo = { allFeatures = true, buildScripts = { enable = true } }, procMacro = { enable = true },
          check = { command = "clippy" },
          inlayHints = { closureReturnTypeHints = { enable = "with_block" }, lifetimeElisionHints = { enable = "skip_trivial" } },
        } },
      } }
    end,
  },
}
