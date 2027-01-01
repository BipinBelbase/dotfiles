return {
    --available below
    --1.mason.nvim
    --2.mason-tool-installer
    --3.lsp-signature.nvim
    --4.nvim-lspconfig

    {
        "L3MON4D3/LuaSnip",
        -- Load friendly-snippets automatically when LuaSnip starts
        config = function()
            require("luasnip.loaders.from_vscode").lazy_load({
                -- Only load these languages for faster startup; comment out lines to load more
                include = { "python", "javascript", "typescript", "c" },
                -- exclude = { "rust", "go" },  -- example of how to skip languages
            })
        end,
    },
    {
        "rafamadriz/friendly-snippets",
    },

    {
        "neovim/nvim-lspconfig",
        ---@class PluginLspOpts
        opts = {
            inlay_hints = { enabled = false },
            ---@type lspconfig.options
            servers = {
                -- Read packages from the project's own .venv (uv makes one), so an
                -- installed import is not marked as an error. Space c v still overrides.
                pyright = {
                    before_init = function(_, config)
                        local venv = config.root_dir and vim.fs.root(config.root_dir, ".venv")
                        local python = venv and (venv .. "/.venv/bin/python")
                        if python and vim.fn.executable(python) == 1 then
                            config.settings.python = config.settings.python or {}
                            config.settings.python.pythonPath = python
                        end
                    end,
                },
                tsserver = {
                    settings = {
                        typescript = {
                            inlayHints = {
                                includeInlayParameterNameHints = "all",
                                includeInlayFunctionLikeReturnTypeHints = true,
                                includeInlayVariableTypeHints = true,
                            },
                        },
                        javascript = {
                            inlayHints = {
                                includeInlayParameterNameHints = "all",
                                includeInlayFunctionLikeReturnTypeHints = true,
                                includeInlayVariableTypeHints = true,
                            },
                        },
                    },
                },
            },
            diagnostics = {
                underline = false, -- ⛔ disable underlines
                signs = {
                    text = {
                        [vim.diagnostic.severity.ERROR] = "",
                        [vim.diagnostic.severity.WARN] = "",
                        [vim.diagnostic.severity.INFO] = "",
                    },
                },
                -- Show the message only on the cursor line (Neovim 0.11+).
                virtual_text = { current_line = true },
                update_in_insert = false,
                severity_sort = true,
            },
        },
    },
    {
        "ray-x/lsp_signature.nvim",
        event = "LspAttach",
        init = function()
            -- Blink can load either before or after the first signature-capable client.
            -- Keep this Insert-only so Select-mode snippet controls stay untouched.
            local select_signature_key = "<C-n>"
            vim.api.nvim_create_autocmd("LspAttach", {
                callback = function(ev)
                    local client = vim.lsp.get_client_by_id(ev.data.client_id)
                    if not client or not client:supports_method("textDocument/signatureHelp", ev.buf) then return end
                    vim.keymap.set("i", select_signature_key, function()
                        local cmp = package.loaded["blink.cmp"]
                        if cmp and cmp.is_menu_visible() then return cmp.select_next() end
                        local signature = require("lsp_signature")
                        if signature.status_line().label ~= "" then signature.signature({ trigger = "NextSignature" }) end
                    end, { buffer = ev.buf, desc = "Next completion or active signature" })
                end,
            })
        end,
        opts = {
            bind = true,
            timer_interval = 200,
            auto_close_after = 3,
            hint_enable = false,
            always_trigger = false,
            handler_opts = {
                border = "rounded",
            },
            max_height = 3,
            max_width = 40,
            floating_window = true,
            floating_window_above_cur_line = true,
            doc_lines = 3,
            fix_pos = false,
            close_timeout = 3000,
        },
    },
    -- lua/plugins/mason.lua
    -- Mason core
    -- 1) Mason core
    {
        "mason.nvim",
        opts = {
            ui = {
                border = "rounded",
                icons = {
                    package_installed = "✓",
                    package_pending = "➜",
                    package_uninstalled = "✗",
                },
            },
        },
    },
    -- 2) Mason Tool Installer wraps mason.nvim to install *any* Mason package
    {
        "WhoIsSethDaniel/mason-tool-installer.nvim",
        dependencies = { "mason.nvim" },
        opts = {
            -- list all your Mason-installed tools here:
            ensure_installed = {
                "prettier", -- Code formatter                      :contentReference[oaicite:13]{index=13}
                "pyright", -- Python LSP                          :contentReference[oaicite:14]{index=14}
                "ruff", -- Python linter                       :contentReference[oaicite:15]{index=15}
                "eslint", -- JavaScript/TypeScript linting       :contentReference[oaicite:5]{index=5}
                "lua_ls", -- Lua LSP                             :contentReference[oaicite:9]{index=9}
                "stylua", -- Lua formatter                       :contentReference[oaicite:21]{index=21}
                "debugpy", -- Python Debugger
                "codelldb", -- Debug Adapter Protocol c or rust              :contentReference[oaicite:3]{index=3}
                -- "clangd", -- C/C++ LSP                           :contentReference[oaicite:2]{index=2}
                -- "ast_grep", -- AST querying                        :contentReference[oaicite:0]{index=0}
                -- "cssls", -- CSS LSP                             :contentReference[oaicite:4]{index=4}
                -- "autoflake", -- Python import cleanup               :contentReference[oaicite:1]{index=1}
                -- "flake8", -- Python linting                      :contentReference[oaicite:6]{index=6}
                -- "jdtls", -- Java LSP                            :contentReference[oaicite:7]{index=7}
                -- "jsonls", -- JSON LSP                            :contentReference[oaicite:8]{index=8}
                -- "markdown-toc", -- Markdown TOC generator              :contentReference[oaicite:10]{index=10}
                -- "markdownlint-cli2", -- Markdown linting                    :contentReference[oaicite:11]{index=11}
                -- "marksman", -- Markdown LSP                        :contentReference[oaicite:12]{index=12}
                -- "rust_analyzer", -- Rust LSP                            :contentReference[oaicite:16]{index=16}
                -- "selene", -- Lua linter                          :contentReference[oaicite:17]{index=17}
                -- "shellcheck", -- Shell script linting                :contentReference[oaicite:18]{index=18}
                -- "shfmt", -- Shell script formatting             :contentReference[oaicite:19]{index=19}
                -- "sqlfluff", -- SQL linter/formatter                :contentReference[oaicite:20]{index=20}
                -- "tailwindcss", -- Tailwind CSS LSP                    :contentReference[oaicite:22]{index=22}
                -- "vtsls", -- Vue TS LSP                          :contentReference[oaicite:24]{index=24}
                -- "ts_ls", -- TypeScript LSP (typescript-language-server) :contentReference[oaicite:23]{index=23}
            },
            -- automatically run installer on startup
            run_on_start = true,
            -- keep things fast by not auto-updating
            auto_update = false,
        },
        config = function(_, opts)
            require("mason-tool-installer").setup(opts)
        end,
    },
}
