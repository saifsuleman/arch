local parsers = {
  "nix", "lua", "bash", "json", "yaml", "toml", "markdown", "markdown_inline",
  "python", "rust", "go", "javascript", "typescript", "kotlin",
}

return {
  "nvim-treesitter/nvim-treesitter",
  branch = "main",
  lazy = false,
  build = ":TSUpdate",
  config = function()
    -- Compiling parsers needs the tree-sitter CLI (pacman: tree-sitter-cli)
    if vim.fn.executable("tree-sitter") == 1 then
      require("nvim-treesitter").install(parsers)
    end

    vim.api.nvim_create_autocmd("FileType", {
      callback = function(ev)
        -- Fails harmlessly for filetypes without an installed parser
        if not pcall(vim.treesitter.start, ev.buf) then
          return
        end
        local lang = vim.treesitter.language.get_lang(ev.match)
        if lang and vim.treesitter.query.get(lang, "indents") then
          vim.bo[ev.buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
        end
      end,
    })
  end,
}
