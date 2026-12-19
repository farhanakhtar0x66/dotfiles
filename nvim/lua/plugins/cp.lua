-- Competitive programming: Competitive Companion → competitest.
local cp = require("config.cp")
local cfg = vim.fn.stdpath("config")
return {
  "xeluxee/competitest.nvim",
  dependencies = { "MunifTanjim/nui.nvim" },
  cmd = "CompetiTest",
  keys = {
    { "<leader>pp", "<cmd>CompetiTest receive problem<cr>", desc = "Receive problem" },
    { "<leader>pc", "<cmd>CompetiTest receive contest<cr>", desc = "Receive contest" },
    { "<leader>pr", "<cmd>CompetiTest run<cr>", desc = "Run testcases" },
    { "<leader>pa", "<cmd>CompetiTest add_testcase<cr>", desc = "Add testcase" },
    { "<leader>pe", "<cmd>CompetiTest edit_testcase<cr>", desc = "Edit testcase" },
    { "<leader>pd", "<cmd>CompetiTest delete_testcase<cr>", desc = "Delete testcase" },
    { "<leader>pu", "<cmd>CompetiTest show_ui<cr>", desc = "Results UI" },
  },
  opts = {
    floating_border = "rounded",
    compile_command = {
      cpp = { exec = cp.cxx(), args = vim.list_extend(vim.deepcopy(cp.cxxflags), { "$(FNAME)", "-o", "$(FNOEXT)" }) },
      c = { exec = "cc", args = { "-std=c2x", "-O2", "-Wall", "-DLOCAL", "$(FNAME)", "-o", "$(FNOEXT)" } },
      rust = { exec = "rustc", args = { "--edition=2024", "-O", "$(FNAME)", "-o", "$(FNOEXT)" } },
    },
    run_command = { cpp = { exec = "./$(FNOEXT)" }, c = { exec = "./$(FNOEXT)" }, rust = { exec = "./$(FNOEXT)" },
      python = { exec = "python3", args = { "$(FNAME)" } } },
    testcases_use_single_file = true,
    maximum_time = 5000,
    output_compare_method = "squish",
    view_output_diff = true,
    template_file = { cpp = cfg .. "/templates/cp.cpp", py = cfg .. "/templates/cp.py" },
    evaluate_template_modifiers = true,
    received_files_extension = "cpp",
    received_problems_path = vim.env.HOME .. "/Documents/CP/$(JUDGE)/$(CONTEST)/$(PROBLEM).$(FEXT)",
    received_contests_directory = vim.env.HOME .. "/Documents/CP/$(JUDGE)/$(CONTEST)",
    received_contests_problems_path = "$(PROBLEM).$(FEXT)",
    received_problems_prompt_path = false,
    received_contests_prompt_directory = false,
  },
}
