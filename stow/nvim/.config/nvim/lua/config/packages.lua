-- Neovim installs the pinned packages. This file applies their settings and
-- preserves the file, command and key triggers used by this configuration.
-- Merge and trigger behavior adapted from lazy.nvim 85c7ff37, Apache-2.0.
local M = { entries = require("config.plugin_pins"), keys = {} }
local after_load = {}
local commands = {}
local module_owner = {}
local started_at = vim.uv.hrtime()

local function is_dict(value)
    return type(value) == "table" and (vim.tbl_isempty(value) or not vim.islist(value))
end

function M.merge(old, new, ...)
    if is_dict(old) and is_dict(new) then
        for key, value in pairs(new) do
            old[key] = M.merge(old[key], value)
        end
    elseif new == vim.NIL then
        old = nil
    elseif new ~= nil then
        old = new
    end
    if select("#", ...) > 0 then
        return M.merge(old, ...)
    end
    return old
end

local function merge_options(old, extra, extend)
    local lists = {}
    for _, key in ipairs(extend or {}) do
        local path = vim.split(key, ".", { plain = true })
        local current = vim.tbl_get(old, unpack(path))
        local additional = vim.tbl_get(extra, unpack(path))
        if type(current) == "table" and type(additional) == "table" then
            lists[key] = vim.list_extend(vim.deepcopy(current), additional)
        end
    end
    old = M.merge(old, vim.deepcopy(extra))
    for key, list in pairs(lists) do
        local path = vim.split(key, ".", { plain = true })
        local target = old
        for index = 1, #path - 1 do
            target = target[path[index]]
        end
        target[path[#path]] = list
    end
    return old
end

local function parts(entry)
    local result = {}
    for _, path in ipairs(entry.settings or {}) do
        local spec = require(path[1])
        if vim.startswith(path[1], "plugins.") then
            for _, override in ipairs(spec) do
                if type(override) == "table" then
                    local repo = override[1]
                    local name = override.name or type(repo) == "string" and repo:match("[^/]+$"):gsub("%.git$", "")
                    if name == entry.name then
                        result[#result + 1] = override
                    end
                end
            end
        else
            for index = 2, #path do
                spec = assert(spec[path[index]], "Missing configuration for " .. entry.name)
            end
            result[#result + 1] = spec
        end
    end
    return result
end

function M.has(name)
    return M.entries[name] ~= nil
end

function M.opts(name)
    local entry = M.entries[name]
    if not entry then
        return {}
    end
    if entry.options then
        return entry.options
    end
    local options, extend = {}, {}
    for _, part in ipairs(entry.parts) do
        extend = part.opts_extend or extend
        if type(part.opts) == "function" then
            options = part.opts(entry, options) or options
        elseif type(part.opts) == "table" then
            options = merge_options(options, part.opts, extend)
        end
    end
    entry.options = options
    return options
end

local mapping_fields = {
    desc = true, remap = true, noremap = true, expr = true, nowait = true,
    silent = true, unique = true, replace_keycodes = true, script = true,
}

function M.mapping_options(key)
    local opts = {}
    for field, value in pairs(key) do
        if mapping_fields[field] then
            opts[field] = value
        end
    end
    return opts
end

local function key_id(lhs, mode, filetypes)
    return vim.api.nvim_replace_termcodes(lhs, true, true, true)
        .. ":" .. mode .. ":" .. table.concat(filetypes or {}, ",")
end

function M.resolve_keys(specs)
    local result = {}
    for _, spec in ipairs(specs or {}) do
        if type(spec) == "string" then
            spec = { spec }
        end
        local filetypes = type(spec.ft) == "string" and { spec.ft } or spec.ft
        local modes = type(spec.mode) == "table" and spec.mode or { spec.mode or "n" }
        for _, mode in ipairs(modes) do
            local key = vim.tbl_extend("force", spec, { lhs = spec[1], rhs = spec[2], mode = mode, ft = filetypes })
            local id = key_id(key.lhs, mode, filetypes)
            if key.rhs == false or key.rhs == vim.NIL then
                result[id] = nil
            else
                result[id] = key
            end
        end
    end
    return result
end

function M.owns_key(lhs, mode)
    return M.keys[key_id(lhs, mode)] ~= nil
end

local function restore_mapping(key, buf)
    local callback = key.placeholders and key.placeholders[buf or 0]
    if not callback then
        return
    end
    local function restore()
        local existing = vim.fn.maparg(key.lhs, key.mode, false, true)
        if existing.callback == callback then
            vim.keymap.del(key.mode, key.lhs, { buffer = buf })
            if key.rhs then
                local opts = M.mapping_options(key)
                opts.buffer = buf
                vim.keymap.set(key.mode, key.lhs, key.rhs, opts)
            end
        end
    end
    if buf and vim.api.nvim_buf_is_valid(buf) then
        vim.api.nvim_buf_call(buf, restore)
    elseif not buf then
        restore()
    end
    key.placeholders[buf or 0] = nil
end

local function install_mapping(key, buf)
    if key.rhs == "" or type(key.rhs) == "string" and key.rhs:lower() == "<nop>" or M.entries[key.plugin].loaded then
        if key.rhs then
            local opts = M.mapping_options(key)
            opts.buffer = buf
            vim.keymap.set(key.mode, key.lhs, key.rhs, opts)
        end
        return
    end
    local callback = function()
        restore_mapping(key, buf)
        M.load(key.plugin)
        local encoded = vim.api.nvim_replace_termcodes("<Ignore>" .. key.lhs, true, true, true)
        vim.api.nvim_feedkeys(encoded, "i", false)
    end
    key.placeholders = key.placeholders or {}
    key.placeholders[buf or 0] = callback
    vim.keymap.set(key.mode, key.lhs, callback, {
        buffer = buf, desc = key.desc, expr = true, nowait = key.nowait,
    })
end

function M.is_loaded(name)
    return M.entries[name] and M.entries[name].loaded or false
end

function M.on_load(name, callback)
    if M.is_loaded(name) then
        callback(name)
        return
    end
    after_load[name] = after_load[name] or {}
    table.insert(after_load[name], callback)
end

local function source_after(path)
    local files = vim.fn.globpath(path, "after/plugin/**/*", false, true)
    table.sort(files)
    for _, file in ipairs(files) do
        if file:match("%.lua$") or file:match("%.vim$") then
            EditorConfig.try(function()
                vim.cmd.source({ file, magic = { file = false } })
            end, { msg = "Failed to source " .. file })
        end
    end
end

function M.load(name)
    local entry = assert(M.entries[name], "Unknown package " .. name)
    if entry.loaded or entry.loading then
        return
    end
    entry.loading = true
    for _, key in pairs(entry.keys) do
        for buf in pairs(vim.deepcopy(key.placeholders or {})) do
            restore_mapping(key, buf ~= 0 and buf or nil)
        end
    end
    for _, command in ipairs(entry.cmd or {}) do
        if commands[command] == name then
            vim.api.nvim_del_user_command(command)
            commands[command] = nil
        end
    end
    local ok, err = xpcall(function()
        vim.cmd.packadd({ name, bang = true, magic = { file = false } })
        for _, dependency in ipairs(entry.dependencies or {}) do
            M.load(dependency)
        end
        vim.cmd.packadd({ name, magic = { file = false } })
        source_after(entry.dir)
        if type(entry.configure) == "function" then
            entry.configure(entry, M.opts(name))
        elseif entry.configure or (entry.has_options and entry.main) then
            require(assert(entry.main, "Missing setup module for " .. name)).setup(M.opts(name))
        end
    end, debug.traceback)
    entry.loading = nil
    if not ok then
        error(err, 0)
    end
    entry.loaded = true
    for _, callback in ipairs(after_load[name] or {}) do
        callback(name)
    end
    after_load[name] = nil
end

local function register_command(command, name)
    if vim.fn.exists(":" .. command) == 2 then
        return
    end
    commands[command] = name
    vim.api.nvim_create_user_command(command, function(args)
        M.load(name)
        local actual = vim.api.nvim_get_commands({})[command] or vim.api.nvim_buf_get_commands(0, {})[command]
        assert(actual, "Package " .. name .. " did not define :" .. command)
        local cmd = { cmd = command, bang = args.bang, mods = args.smods, args = args.fargs }
        if args.range > 0 then
            cmd.range = args.range == 1 and { args.line1 } or { args.line1, args.line2 }
        end
        if args.args ~= "" and actual.nargs:find("[1?]") then
            cmd.args = { args.args }
        end
        vim.cmd(cmd)
    end, {
        bang = true, range = true, nargs = "*",
        complete = function(_, line)
            M.load(name)
            return vim.fn.getcompletion(line, "cmdline")
        end,
    })
end

local event_before = { FileType = "BufReadPost", BufReadPost = "BufReadPre" }

local function event_snapshot(event, buf, data)
    local events = {}
    while event do
        local groups = {}
        for _, autocmd in ipairs(vim.api.nvim_get_autocmds({ event = event })) do
            if autocmd.group then
                groups[autocmd.group] = true
            end
        end
        table.insert(events, 1, { event = event, groups = groups, buf = buf, data = data })
        event, data = event_before[event], nil
    end
    return events
end

local function replay_events(events)
    for _, state in ipairs(events) do
        if state.event == "FileType" then
            vim.api.nvim_exec_autocmds(state.event, { buffer = state.buf, modeline = false, data = state.data })
        else
            for _, autocmd in ipairs(vim.api.nvim_get_autocmds({ event = state.event })) do
                local group = autocmd.group
                if group and not state.groups[group] then
                    state.groups[group] = true
                    vim.api.nvim_exec_autocmds(state.event, {
                        buffer = state.buf, group = group, modeline = false, data = state.data,
                    })
                end
            end
        end
    end
end

local function register_events(entry)
    if entry.ft then
        vim.api.nvim_create_autocmd("FileType", {
            pattern = entry.ft,
            once = true,
            callback = function(ev)
                if not entry.loaded then
                    local state = event_snapshot(ev.event, ev.buf, ev.data)
                    M.load(entry.name)
                    replay_events(state)
                end
            end,
        })
    end
    for _, event in ipairs(entry.event or {}) do
        local name, pattern = event:match("^(%S+)%s+(.+)$")
        name = name or event
        if name == "LazyFile" then
            name = { "BufReadPost", "BufNewFile", "BufWritePre" }
        elseif name == "VeryLazy" then
            name, pattern = "User", "VeryLazy"
        end
        vim.api.nvim_create_autocmd(name, {
            pattern = pattern,
            once = true,
            callback = function(ev)
                if not entry.loaded then
                    local state = event_snapshot(ev.event, ev.buf, ev.data)
                    M.load(entry.name)
                    replay_events(state)
                end
            end,
        })
    end
end

local function index_modules(entry)
    local root = entry.dir .. "/lua"
    if vim.uv.fs_stat(root) then
        for mod in vim.fs.dir(root) do
            if mod:match("%.lua$") or vim.uv.fs_stat(root .. "/" .. mod .. "/init.lua") then
                module_owner[mod:gsub("%.lua$", "")] = entry.name
            end
        end
    end
    if entry.main then
        module_owner[entry.main] = entry.name
    end
end

function M.build(entry)
    if entry.build == "make" then
        local result = vim.system({ "make" }, { cwd = entry.dir, text = true }):wait()
        assert(result.code == 0, result.stderr or result.stdout)
    end
end

function M.setup()
    local specs = {}
    local names = vim.tbl_keys(M.entries)
    table.sort(names)
    for _, name in ipairs(names) do
        local entry = M.entries[name]
        entry.name = name
        specs[#specs + 1] = { name = name, src = entry.src, version = entry.version }
    end
    vim.api.nvim_create_autocmd("PackChanged", {
        callback = function(ev)
            local entry = M.entries[ev.data.spec.name]
            if entry and (ev.data.kind == "install" or ev.data.kind == "update") then
                M.build(vim.tbl_extend("force", entry, { dir = ev.data.path }))
            end
        end,
    })
    vim.pack.add(specs, {
        confirm = false,
        load = function(info)
            M.entries[info.spec.name].dir = info.path
        end,
    })
    for _, name in ipairs(names) do
        local entry = M.entries[name]
        index_modules(entry)
        entry.parts = parts(entry)
        local key_specs = {}
        for _, part in ipairs(entry.parts) do
            entry.initialize = part.init or entry.initialize
            if part.config ~= nil then
                entry.configure = part.config
            end
            entry.has_options = part.opts ~= nil or entry.has_options
            if type(part.keys) == "function" then
                key_specs = part.keys(entry, key_specs) or key_specs
            elseif type(part.keys) == "table" then
                vim.list_extend(key_specs, vim.deepcopy(part.keys))
            end
        end
        entry.keys = M.resolve_keys(key_specs)
        for id, key in pairs(entry.keys) do
            key.plugin = name
            M.keys[id] = key
        end
    end
    table.insert(package.loaders, 2, function(module)
        local prefix = module
        while prefix and not module_owner[prefix] do
            prefix = prefix:match("^(.*)%.[^.]+$")
        end
        local name = module_owner[prefix]
        if name and not (M.is_loaded(name) or M.entries[name].loading) then
            package.loaded[module] = nil
            M.load(name)
            local loaded = package.loaded[module]
            if loaded then
                return function()
                    return loaded
                end
            end
        end
    end)
    for _, name in ipairs(names) do
        local entry = M.entries[name]
        register_events(entry)
        for _, cmd in ipairs(entry.cmd or {}) do
            register_command(cmd, name)
        end
        if entry.initialize then
            entry.initialize(entry)
        end
    end
    for _, key in pairs(M.keys) do
        if key.ft then
            vim.api.nvim_create_autocmd("FileType", {
                pattern = key.ft,
                callback = function(ev)
                    install_mapping(key, ev.buf)
                end,
            })
        else
            install_mapping(key)
        end
    end
    table.sort(names, function(a, b)
        local ap, bp = M.entries[a].priority or 50, M.entries[b].priority or 50
        return ap == bp and a < b or ap > bp
    end)
    for _, name in ipairs(names) do
        if M.entries[name].startup then
            M.load(name)
        end
    end
end

function M.stats()
    local count, loaded = 0, 0
    for _, entry in pairs(M.entries) do
        count = count + 1
        loaded = loaded + (entry.loaded and 1 or 0)
    end
    return { count = count, loaded = loaded, startuptime = (vim.uv.hrtime() - started_at) / 1e6 }
end

return M
