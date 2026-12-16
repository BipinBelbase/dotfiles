-- Adapted from LazyVim 99970099, Apache-2.0.
local packages = require("config.packages")
local M = {}

function M.set(filter, specs)
    for _, key in pairs(packages.resolve_keys(specs)) do
        local methods = type(key.has) == "table" and key.has or { key.has or false }
        for _, method in ipairs(methods) do
            local opts = packages.mapping_options(key)
            opts.lsp = vim.deepcopy(filter)
            if method then
                opts.lsp.method = method:find("/", 1, true) and method or "textDocument/" .. method
            end
            opts.enabled = key.enabled
            Snacks.keymap.set(key.mode, key.lhs, key.rhs, opts)
        end
    end
end

return M
