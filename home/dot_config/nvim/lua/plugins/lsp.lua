return {
  "neovim/nvim-lspconfig",
  lazy = false,
  config = function()
    vim.opt.completeopt = { "menuone", "noselect", "popup" }

    vim.lsp.config("lua_ls", {
      cmd = { "lua-language-server" },
      filetypes = { "lua" },
      root_markers = { ".luarc.json", ".luarc.jsonc", ".git" },
    })

    vim.lsp.config("nil_ls", {
      cmd = { "nil" },
      filetypes = { "nix" },
      root_markers = { "flake.nix", ".git" },
    })

    vim.lsp.config("rust_analyzer", {
      cmd = { "rust-analyzer" },
      filetypes = { "rust" },
      root_markers = { "Cargo.toml", ".git" },
    })

    vim.lsp.config("kotlin_language_server", {
      cmd = { "kotlin-language-server" },
      filetypes = { "kotlin" },
      root_markers = { "build.gradle", "build.gradle.kts", "settings.gradle", "settings.gradle.kts", ".git" },
    })

    vim.lsp.config("zls", {
      cmd = { "zls" },
      filetypes = { "zig" },
      root_markers = { "build.zig", ".git" },
    })

    vim.lsp.config("clangd", {
      cmd = { "clangd" },
      filetypes = { "c", "cpp" },
      root_markers = { ".clangd", "compile_commands.json", "compile_flags.txt", ".git" },
    })

    -- Only enable servers that are actually installed
    for _, name in ipairs({ "lua_ls", "nil_ls", "rust_analyzer", "kotlin_language_server", "zls", "clangd", "vtsls" }) do
      if vim.fn.executable(vim.lsp.config[name].cmd[1]) == 1 then
        vim.lsp.enable(name)
      end
    end

    vim.api.nvim_create_autocmd("LspAttach", {
      callback = function(ev)
        local opts = { buffer = ev.buf, remap = false }

        -- Suggestions as you type: <C-n>/<C-p> for next/previous, <C-Space> to accept
        local client = vim.lsp.get_client_by_id(ev.data.client_id)
        if client and client:supports_method("textDocument/completion") then
          vim.lsp.completion.enable(true, client.id, ev.buf, { autotrigger = true })
          vim.bo[ev.buf].complete = "o,.,w,b"
          vim.bo[ev.buf].autocomplete = true
          vim.keymap.set("i", "<C-Space>", function()
            if vim.fn.pumvisible() == 0 then
              return "<C-x><C-o>" -- no menu yet: open it
            end
            -- Nothing selected: take the first suggestion
            return vim.fn.complete_info({ "selected" }).selected == -1 and "<C-n><C-y>" or "<C-y>"
          end, { buffer = ev.buf, expr = true, desc = "Accept suggestion" })
        end

        vim.keymap.set("n", "gd", function() vim.lsp.buf.definition() end, opts)
        vim.keymap.set("n", "K", function() vim.lsp.buf.hover() end, opts)
        vim.keymap.set("n", "<leader>vws", function() vim.lsp.buf.workspace_symbol() end, opts)
        vim.keymap.set("n", "<leader>vd", function() vim.diagnostic.open_float() end, opts)
        vim.keymap.set("n", "<leader>vca", function() vim.lsp.buf.code_action() end, opts)
        vim.keymap.set("n", "<leader>vrr", function() vim.lsp.buf.references() end, opts)
        vim.keymap.set("n", "<leader>vrn", function() vim.lsp.buf.rename() end, opts)
        vim.keymap.set("i", "<C-h>", function() vim.lsp.buf.signature_help() end, opts)
        vim.keymap.set("n", "[d", function() vim.diagnostic.goto_prev() end, opts)
        vim.keymap.set("n", "]d", function() vim.diagnostic.goto_next() end, opts)
      end,
    })
  end,
}
