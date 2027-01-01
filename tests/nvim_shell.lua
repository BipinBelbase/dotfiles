-- Drive real PTYs without loading the user's shell profile.
local api, fn = vim.api, vim.fn
vim.g.mapleader = " "
dofile(vim.env.REPO_ROOT .. "/stow/nvim/.config/nvim/lua/config/keymaps.lua")
local prompts, answer = 0, 1
fn.confirm = function()
    prompts = prompts + 1
    return answer
end
local function key(keys)
    api.nvim_feedkeys(keys, "mx", false)
    vim.cmd.stopinsert()
end
local function open()
    key(" tt")
    local job = assert(vim.b.terminal_job_id)
    fn.chansend(job, "echo ready > ~/ready\n")
    assert(vim.wait(3000, function() return fn.filereadable(vim.env.HOME .. "/ready") == 1 end))
    fn.delete(vim.env.HOME .. "/ready")
    vim.wait(60)
    return job
end
local function stopped(id)
    assert(fn.jobwait({ id }, 2000)[1] ~= -1, "shell left alive")
end
local editor = api.nvim_get_current_win()
local first = open()
key("q")
assert(api.nvim_get_current_win() == editor and prompts == 0, "idle q")
stopped(first)
local second = open()
local third = open()
stopped(second)
assert(third ~= second and prompts == 0)
key("q")
stopped(third)

for _, suffix in ipairs({ "", " &" }) do
    local job = open()
    local pidfile = vim.env.HOME .. "/job"
    fn.chansend(job, [[/bin/sh -c 'echo $$ > ~/job; exec /bin/sleep 15']] .. suffix .. "\n")
    assert(vim.wait(2000, function() return fn.getfsize(pidfile) > 0 end))
    local pid = tonumber(fn.readfile(pidfile)[1])
    fn.delete(pidfile)
    prompts, answer = 0, 1
    key("q")
    key(" tt")
    local target = api.nvim_get_current_win()
    vim.cmd("qa!")
    assert(vim.wait(1000, function()
        return api.nvim_get_current_win() == target and #api.nvim_list_tabpages() == 1
    end), "quit changed the original layout")
    assert(prompts == 3 and vim.b.terminal_job_id == job and vim.uv.kill(pid, 0), "job lost on cancel")
    answer = 2
    key("q")
    stopped(job)
    assert(prompts == 4 and api.nvim_get_current_win() == editor)
    assert(vim.wait(2000, function()
        local state = fn.system({ "/bin/ps", "-p", tostring(pid), "-o", "state=" })
        return vim.trim(state) == "" or state:match("^%s*Z")
    end, 50), "child still running after explicit stop")
end

-- Simulate an unavailable process check. Default to keeping the shell.
local job = open()
local system = vim.system
vim.system = function() error("ps unavailable") end
prompts, answer = 0, 1
key("q")
vim.system = system
assert(prompts == 1 and fn.jobwait({ job }, 0)[1] == -1)
fn.chansend(job, "exit\n")
stopped(job)
key("q")
assert(api.nvim_get_current_win() == editor)
fn.writefile({ "complete" }, vim.env.HOME .. "/checked")
