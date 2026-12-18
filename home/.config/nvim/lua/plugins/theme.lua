return {
  "rose-pine/neovim",
  name = "rose-pine",
  lazy = false,
  priority = 1000,
  config = function()
    -- No background of its own, so the terminal's opacity shows through
    require("rose-pine").setup({ styles = { transparency = true } })
    vim.cmd.colorscheme("rose-pine-moon")
  end,
}
