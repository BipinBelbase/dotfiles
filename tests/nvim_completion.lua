-- Use Blink's real mapping and fallback code with deterministic menu and LSP state.
local api = vim.api
local dir = vim.env.REPO_ROOT .. "/stow/nvim/.config/nvim/lua/plugins/"
vim.opt.rtp:prepend(vim.env.NVIM_TEST_PLUGINS .. "/blink.cmp")
local opts = {}
for _, spec in ipairs(dofile(dir .. "editor.lua")) do
    if spec[1] == "saghen/blink.cmp" then spec.opts(spec, opts) end
end
local visible, selected, cycled = false, 0, 0
package.loaded["blink.cmp.config"] = { enabled = function() return true end }
package.loaded["blink.cmp"] = {
    is_menu_visible = function() return visible end,
    select_next = function()
        if not visible then return end
        selected = selected + 1
        return true
    end,
}
package.loaded.lsp_signature = {
    status_line = function() return { label = "call()" } end,
    signature = function(request)
        assert(request.trigger == "NextSignature")
        cycled = cycled + 1
    end,
}
vim.lsp.get_client_by_id = function() return { supports_method = function() return true end } end
for _, spec in ipairs(dofile(dir .. "lsp_masons.lua")) do
    if spec[1] == "ray-x/lsp_signature.nvim" then
        assert(not spec.opts.select_signature_key, "signature plugin steals Ctrl+n on late attach")
        spec.init()
    end
end
local function attach()
    api.nvim_exec_autocmds("LspAttach", { buffer = 0, data = { client_id = 1 } })
end
local function blink()
    require("blink.cmp.keymap.apply").keymap_to_current_buffer({ ["<C-n>"] = opts.keymap["<C-n>"] })
end
for _, first in ipairs({ blink, attach }) do
    vim.cmd.enew()
    first()
    if first == blink then attach() else blink() end
    selected, cycled, visible = 0, 0, true
    local key = vim.fn.maparg("<C-n>", "i", false, true).callback
    key()
    assert(selected == 1 and cycled == 0, "completion lost priority")
    visible = false
    key()
    assert(vim.wait(500, function() return cycled == 1 end) and selected == 1, "signature lost")
    assert(vim.fn.maparg("<C-n>", "s") == "", "unexpected Select-mode mapping")
end
