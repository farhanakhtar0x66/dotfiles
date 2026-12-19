-- Shared C++ toolchain for competitest and <leader>r. Real GCC if installed (g++-NN),
-- else Apple clang with the bits/stdc++.h shim in ../../cp/include.
local M = { include = vim.fn.stdpath("config") .. "/cp/include" }
M.cxxflags = { "-std=c++23", "-O2", "-Wall", "-Wextra", "-DLOCAL", "-I" .. M.include }
function M.cxx()
  for v = 20, 12, -1 do if vim.fn.executable("g++-" .. v) == 1 then return "g++-" .. v end end
  return "clang++"
end
return M
