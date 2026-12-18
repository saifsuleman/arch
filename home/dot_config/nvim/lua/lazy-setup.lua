-- Bootstrap lazy.nvim
local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not vim.uv.fs_stat(lazypath) then
  local out = vim.fn.system({
    "git", "clone", "--filter=blob:none", "--branch=stable",
    "https://github.com/folke/lazy.nvim.git", lazypath,
  })
  if vim.v.shell_error ~= 0 then
    error("Failed to clone lazy.nvim:\n" .. out)
  end
end
vim.opt.rtp:prepend(lazypath)

-- Loads every spec in lua/plugins/*.lua
require("lazy").setup({
  spec = { { import = "plugins" } },
  install = { colorscheme = { "rose-pine-moon", "habamax" } },
  change_detection = { notify = false },
  rocks = { enabled = false },
})
