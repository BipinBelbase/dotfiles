-- Each invocation has a fresh Harpoon instance and the same temporary data directory.
vim.g.mapleader = " "
vim.fn.mkdir(vim.fn.stdpath("data"), "p")
local plugins = assert(vim.env.NVIM_TEST_PLUGINS)
vim.opt.rtp:prepend({ plugins .. "/harpoon", plugins .. "/plenary.nvim" })
local lua = vim.env.REPO_ROOT .. "/stow/nvim/.config/nvim/lua/"
dofile(lua .. "config/keymaps.lua")
local function path(folder, stem) return vim.env.SANDBOX .. "/" .. folder .. "/" .. stem .. ".lua" end
local function edit(folder, stem) vim.cmd.edit(vim.fn.fnameescape(path(folder, stem))) end
local function keys(seq) vim.api.nvim_feedkeys(seq, "mx", false) end
local order = arg[1]
edit(order:sub(1, 1), #order == 1 and "one" or "two")
for _, spec in ipairs(dofile(lua .. "plugins/editor.lua")) do
    if spec[1] == "ThePrimeagen/harpoon" then
        if spec.config then spec.config(spec, spec.opts) else require("harpoon"):setup(spec.opts) end
        for _, key in ipairs(spec.keys()) do
            if key[2] then vim.keymap.set("n", key[1], key[2]) end
        end
    end
end
if #order == 1 then
    keys(" ha")
    assert(vim.v.errmsg == "", vim.v.errmsg)
else
    for folder in order:gmatch(".") do
        edit(folder, "two")
        keys(" 1")
        assert(vim.api.nvim_buf_get_name(0) == path(folder, "one"), "missing pin in " .. folder)
    end
end
vim.cmd.qa()
