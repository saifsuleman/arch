return {
  "nvim-tree/nvim-tree.lua",
  dependencies = { "nvim-tree/nvim-web-devicons" },
  cmd = { "NvimTreeToggle", "NvimTreeFocus" },
  keys = {
    {
      "<leader>e",
      function()
        if vim.bo.filetype == "NvimTree" then
          vim.cmd.wincmd("p") -- back to the previous window
        else
          vim.cmd.NvimTreeFocus() -- opens the tree if it's closed
        end
      end,
      desc = "Focus file tree / go back",
    },
    { "<leader>t", "<cmd>NvimTreeToggle<CR>", desc = "Toggle file tree" },
  },
  opts = {
    -- Leave :Ex (<leader>pv) and opening directories to netrw
    hijack_netrw = false,
    hijack_directories = { enable = false },
    -- Highlight the file you're editing in the tree
    update_focused_file = { enable = true },
  },
}
