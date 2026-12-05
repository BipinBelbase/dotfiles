-- Setup helpers adapted from LazyVim 99970099, Apache-2.0.
local packages = require("config.packages")
local M = {
    config = require("config.defaults.config"),
    has = packages.has,
    on_load = packages.on_load,
    opts = packages.opts,
    merge = packages.merge,
}

local utilities = { "cmp", "format", "lsp", "lualine", "mini", "pick", "root", "terminal", "treesitter" }
setmetatable(M, {
    __index = function(_, name)
        if vim.tbl_contains(utilities, name) then
            M[name] = require("config.defaults.util." .. name)
            return M[name]
        end
    end,
})

function M.has_extra(name)
    return name == "editor.refactoring"
end

function M.is_win()
    return vim.fn.has("win32") == 1
end

function M.norm(path)
    if path:sub(1, 1) == "~" then
        path = vim.uv.os_homedir():gsub("[/\\]$", "") .. path:sub(2)
    end
    return (path:gsub("\\", "/"):gsub("/+", "/"):gsub("/$", ""))
end

function M.dedup(values)
    local seen, result = {}, {}
    for _, value in ipairs(values) do
        if not seen[value] then
            seen[value] = true
            result[#result + 1] = value
        end
    end
    return result
end

for name, level in pairs({ info = vim.log.levels.INFO, warn = vim.log.levels.WARN, error = vim.log.levels.ERROR }) do
    M[name] = function(message, opts)
        message = type(message) == "table" and table.concat(message, "\n") or message
        vim.notify(message, level, opts or { title = "Neovim" })
    end
end

function M.try(fn, opts)
    local ok, result = xpcall(fn, debug.traceback)
    if ok then
        return result
    end
    M.error(((opts and opts.msg) or "Error") .. "\n" .. result)
end

function M.deprecate(old, new)
    M.warn(old .. " is deprecated. Use " .. new .. ".")
end

function M.memoize(fn)
    local cache = {}
    return function(...)
        local key = vim.inspect({ ... })
        if cache[key] == nil then
            cache[key] = fn(...)
        end
        return cache[key]
    end
end

function M.on_very_lazy(fn)
    vim.api.nvim_create_autocmd("User", { pattern = "VeryLazy", callback = fn })
end

function M.safe_keymap_set(mode, lhs, rhs, opts)
    local modes = type(mode) == "table" and mode or { mode }
    modes = vim.tbl_filter(function(m)
        return not packages.owns_key(lhs, m)
    end, modes)
    if #modes > 0 then
        opts = vim.tbl_extend("force", { silent = true }, opts or {})
        if not vim.g.vscode then
            opts.remap = nil
        end
        Snacks.keymap.set(modes, lhs, rhs, opts)
    end
end

function M.create_undo()
    if vim.api.nvim_get_mode().mode == "i" then
        local undo_break = vim.api.nvim_replace_termcodes("<C-g>u", true, true, true)
        vim.api.nvim_feedkeys(undo_break, "n", false)
    end
end

function M.statuscolumn()
    return package.loaded.snacks and require("snacks.statuscolumn").get() or ""
end

local defaults = {}

function M.set_default(option, value)
    local current = vim.api.nvim_get_option_value(option, { scope = "local" })
    local global = M.config._options[option] or vim.api.nvim_get_option_value(option, { scope = "global" })
    defaults[option .. "=" .. tostring(value)] = true
    if current ~= global and not defaults[option .. "=" .. tostring(current)] then
        local info = vim.api.nvim_get_option_info2(option, { scope = "local" })
        local last = vim.fn.getscriptinfo({ sid = info.last_set_sid })[1]
        if not last or not vim.startswith(last.name, vim.env.VIMRUNTIME) then
            return false
        end
    end
    vim.api.nvim_set_option_value(option, value, { scope = "local" })
    return true
end

return M
