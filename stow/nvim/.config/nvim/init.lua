_G.EditorConfig = require("config.helpers")
local packages = require("config.packages")

require("config.defaults.config.options")
require("config.options")
if vim.g.deprecation_warnings == false then
    vim.deprecate = function() end
end
EditorConfig.config._options = {
    indentexpr = vim.o.indentexpr,
    foldmethod = vim.o.foldmethod,
    foldexpr = vim.o.foldexpr,
}

vim.lsp.handlers["$/progress"] = function() end
vim.diagnostic.config({
    severity = { min = vim.diagnostic.severity.ERROR },
    signs = { severity = { min = vim.diagnostic.severity.ERROR } },
    virtual_text = false,
    float = { severity = { min = vim.diagnostic.severity.ERROR } },
})

vim.go.loadplugins = false
vim.cmd("filetype plugin indent on")
vim.cmd("syntax enable")

local skip = { gzip = true, tarPlugin = true, tohtml = true, tutor = true, zipPlugin = true }
local builtin = vim.fn.glob(vim.env.VIMRUNTIME .. "/plugin/**/*", false, true)
table.sort(builtin)
for _, file in ipairs(builtin) do
    if (file:match("%.lua$") or file:match("%.vim$")) and not skip[vim.fn.fnamemodify(file, ":t:r")] then
        vim.cmd.source({ file, magic = { file = false } })
    end
end

packages.setup()
require("tokyonight").load()

local function setup_autocmds()
    require("config.defaults.config.autocmds")
    require("config.autocmds")
end

if vim.fn.argc(-1) > 0 then
    setup_autocmds()
end
vim.api.nvim_create_autocmd("VimEnter", {
    once = true,
    callback = function()
        vim.schedule(function()
            setup_autocmds()
            vim.api.nvim_exec_autocmds("User", { pattern = "VeryLazy", modeline = false })
            require("config.defaults.config.keymaps")
            require("config.keymaps")
            EditorConfig.format.setup()
            EditorConfig.root.setup()
        end)
    end,
})
