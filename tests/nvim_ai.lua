-- Run through editor.bats only. No login, provider executable or network needed.
local api, fn = vim.api, vim.fn
local dir = assert(vim.env.SANDBOX)
local config = assert(vim.env.REPO_ROOT) .. "/stow/nvim/.config/nvim"
local home = vim.env.HOME
local bin = dir .. "/bin"
vim.g.mapleader = " "
vim.opt.rtp:prepend(config)
vim.o.autochdir = true
vim.o.hidden = true
local function git(cwd, ...)
    local result = vim.system({ "git", ... }, { cwd = cwd }):wait()
    assert(result.code == 0, result.stderr)
end
local disk = { "before", "one", "two", "after" }
local function fixture(name)
    local root = dir .. "/" .. name
    fn.mkdir(root .. "/src", "p")
    fn.writefile(disk, root .. "/src/main.lua")
    fn.writefile({ "private" }, root .. "/.gitignore")
    git(root, "init", "-q")
    git(root, "add", ".")
    git(root, "-c", "user.name=Test", "-c", "user.email=test@example.invalid", "commit", "-qm", "Initial")
    return root
end
local first, second = fixture("one project"), fixture("two")
local path = first .. "/src/main.lua"
local function write(name, value)
    fn.writefile({ value }, home .. "/" .. name)
end
local function read(name)
    return table.concat(fn.readfile(home .. "/" .. name), "\n")
end
local function mock(name)
    local script = [[#!/bin/sh
set -eu
test -z "${ANTHROPIC_API_KEY-}${OPENAI_API_KEY-}" || exit 7
echo "${0##*/} $PWD $*" >> "$HOME/log"
case "$*" in
  *"login status"*) read -r status < "$HOME/status"; echo "$status" >&2; exit 0 ;;
  *"auth status"*) read -r status < "$HOME/status"; echo "$status"; exit 0 ;;
  *--ephemeral*|*--no-session-persistence*)
    while IFS= read -r line || [ -n "$line" ]; do echo "$line"; done > "$HOME/in"
    read -r reply < "$HOME/reply"
    case "$reply" in
      wait) echo "$$" > "$HOME/pid"; exec /bin/sleep 20 ;;
      offline) exit 1 ;;
      *) echo "$reply" ;;
    esac ;;
  *) echo ready; read -r input ;;
esac]]
    fn.writefile(vim.split(script, "\n"), bin .. "/" .. name)
    fn.setfperm(bin .. "/" .. name, "rwxr-xr-x")
end

-- Only the doubles and Git can resolve through PATH, even in the missing-CLI case.
assert(vim.uv.fs_symlink(fn.exepath("git"), bin .. "/git"))
vim.env.PATH = bin
vim.env.OPENAI_API_KEY, vim.env.ANTHROPIC_API_KEY = "test", "test"
mock("codex")
local choice, approve, warning = 1, true, ""
vim.ui.select = function(items, _, cb) cb(items[choice]) end
vim.ui.input = function(_, cb) cb("Explain or plan") end
fn.confirm = function() return approve and 2 or 1 end
vim.notify = function(msg) warning = msg end
local function keys(sequence)
    warning = ""
    api.nvim_feedkeys(vim.keycode(sequence), "mx", false)
    assert(vim.v.errmsg == "", vim.v.errmsg)
end
local function edit(file) vim.cmd.edit(fn.fnameescape(file)) end
local function lines(buf) return api.nvim_buf_get_lines(buf or 0, 0, -1, false) end
local function visible(text)
    return table.concat(lines(), "\n"):find(text, 1, true) ~= nil
end
local function wait(check)
    assert(vim.wait(3000, check, 10), warning .. " " .. vim.inspect(lines()))
end
local function expect(text) wait(function() return visible(text) end) end

edit(path)
local original = api.nvim_get_current_buf()
local spec = dofile(config .. "/lua/plugins/ai.lua")[1]
for _, key in ipairs(spec.keys) do
    vim.keymap.set(key.mode or "n", key[1], key[2], { desc = key.desc })
end
vim.keymap.set("n", "gr", "<Nop>", { buffer = original, desc = "References" })
local function preserved()
    assert(api.nvim_get_current_buf() == original)
    assert(fn.maparg("gr", "n", false, true).desc == "References")
    for _, key in ipairs({ "ga", "y", "n", "q", "u", " ay", " an", " ax" }) do
        assert(fn.maparg(key, "n") == "", key)
    end
end
keys("ggIunsaved <Esc>GIunsaved <Esc>")
local unsaved = lines()
assert(not package.loaded["config.ai"])
keys(" as")
assert(fn.filereadable(home .. "/log") == 0)
approve = false
keys(" ae")
assert(fn.filereadable(home .. "/log") == 0)
approve = true
write("status", "API key")
keys(" ae")
assert(warning:find("unconfirmed") and fn.filereadable(home .. "/in") == 0, warning)
write("status", "Logged in using ChatGPT")
write("reply", "Answer")
keys(" ae")
expect("Answer")
assert(read("in"):find("whole file") and read("in"):find("unsaved before"))
assert(read("log"):find("--sandbox read-only", 1, true))
assert(read("log"):find('login status -c cli_auth_credentials_store="auto"', 1, true))
assert(read("log"):find('--ignore-user-config -c cli_auth_credentials_store="auto"', 1, true))
keys("q")
preserved()

local function plan(selection)
    choice = 2
    write("reply", "Plan and risks")
    keys(selection .. " ae")
    expect("Plan and risks")
    assert(read("in"):find("lines 2-3", 1, true), read("in"))
end
local function review(selection, reply)
    plan(selection)
    write("reply", reply)
    keys(" ae")
    expect("@@")
    assert(vim.deep_equal(lines(original), unsaved))
    assert(vim.deep_equal(fn.readfile(path), disk))
end
review("3GVk", '["ONE","TWO"]')
assert(visible("-one") and visible("+ONE"))
keys(" an")
preserved()
assert(vim.deep_equal(lines(), unsaved))
review("2Gvj", '["ONE","TWO"]')
keys(" ay")
assert(vim.deep_equal(lines(), { unsaved[1], "ONE", "TWO", unsaved[4] }))
assert(vim.deep_equal(fn.readfile(path), disk) and vim.bo.modified)
keys("u")
assert(vim.deep_equal(lines(), unsaved))
review("2GVj", '["start","one","two","end"]')
keys(" aj")
assert(visible("+end"))
keys(" ak")
assert(visible("+start"))
keys(" aj ay")
keys(" ay")
assert(vim.deep_equal(lines(), { unsaved[1], "start", "one", "two", "end", unsaved[4] }))
keys("u")
assert(vim.deep_equal(lines(), unsaved))
review("2GVj", '["start","one","two","end"]')
keys(" an ay")
assert(vim.deep_equal(lines(), { unsaved[1], "one", "two", "end", unsaved[4] }))
keys("u")
review("2GVj", '["one"]')
keys(" ay")
assert(vim.deep_equal(lines(), { unsaved[1], "one", unsaved[4] }))
keys("u")
review("2GVj", '["ONE"]')
keys(" ax")
preserved()
assert(vim.deep_equal(lines(), unsaved))
plan("2GVj")
write("reply", '{"unexpected":"edit"}')
keys(" ae")
wait(function() return warning:find("Expected a list") end)
assert(vim.deep_equal(lines(), unsaved))
plan("2GVj")
write("reply", '["Blocked"]')
keys(" ae")
api.nvim_buf_set_lines(original, 0, 1, true, { "new typing" })
wait(function() return warning:find("changed") end)
assert(lines()[1] == "new typing")
write("reply", "wait")
keys(" ae")
expect("Waiting")
wait(function() return fn.filereadable(home .. "/pid") == 1 end)
local pid = tonumber(read("pid"))
assert(vim.uv.kill(pid, 0))
keys(" ax")
wait(function() return not vim.uv.kill(pid, 0) end)
preserved()
keys(" ac")
assert(warning:find("Unsaved"), warning)
vim.cmd("edit!")
fn.writefile({ "user work" }, first .. "/extra")
keys(" ac")
assert(warning:find("clean worktree"), warning)
assert(fn.readfile(first .. "/extra")[1] == "user work")
fn.rename(first .. "/extra", dir .. "/saved")
fn.writefile({ "secret" }, first .. "/private")
edit(first .. "/private")
keys(" ae")
assert(warning:find("Ignored"), warning)
edit(path)

local function terminal(key, root)
    keys(key)
    expect("ready")
    assert(vim.b.ai_root == root)
    local buf = api.nvim_get_current_buf()
    vim.cmd.stopinsert()
    keys("q")
    assert(api.nvim_buf_is_valid(buf))
    return buf
end
local agent = terminal(" ac", first)
local chat = terminal(" aa", first)
assert(agent ~= chat and terminal(" ac", first) == agent)
assert(read("log"):find(first .. " ", 1, true))
edit(second .. "/src/main.lua")
assert(terminal(" ac", second) ~= agent)
edit(path)
fn.writefile({ "tracked change" }, path)
fn.writefile({ "untracked contents" }, first .. "/extra")
keys(" ar")
assert(visible("+tracked change") and visible("?? extra") and not visible("untracked contents"))
assert(not visible("secret"))
keys("q")
choice = 2
keys(" as")
keys(" aa")
assert(warning:find("missing"), warning)
mock("claude")
write("status", '{"loggedIn":true,"authMethod":"api_key"}')
keys(" aa")
assert(warning:find("unconfirmed"), warning)
write("status", '{"loggedIn":true,"authMethod":"claude.ai"}')
assert(terminal(" aa", first) ~= chat)
choice = 1
write("reply", "Claude answer")
keys(" ae")
expect("Claude answer")
assert(read("log"):find("--strict-mcp-config", 1, true))
assert(read("log"):find("--tools  --disable-slash-commands -p --no-session-persistence", 1, true))
keys("q")
write("reply", "offline")
keys(" ae")
wait(function() return warning:find("failed") end)
assert(fn.readfile(home .. "/log")[#fn.readfile(home .. "/log")]:find("^claude "))
choice = 1
keys(" as")
keys(" ac")
assert(api.nvim_get_current_buf() == agent)
local id = vim.b.terminal_job_id
vim.cmd.stopinsert()
keys(" ax")
wait(function() return fn.jobwait({ id }, 0)[1] ~= -1 end)
print("AI entry points passed")
