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
  --version) read -r version < "$HOME/version"; echo "$version (Claude Code)"; exit 0 ;;
  *"mcp list --json"*) read -r servers < "$HOME/mcp"; echo "$servers"; exit 0 ;;
  *"login status"*) read -r status < "$HOME/status"; echo "$status" >&2; exit 0 ;;
  *"auth status"*) read -r status < "$HOME/status"; echo "$status"; exit 0 ;;
  *--ephemeral*|*--no-session-persistence*)
    if [ "${0##*/}" = claude ]; then
      test "$CLAUDE_CODE_DISABLE_ATTACHMENTS" = 1
      test "$CLAUDE_CODE_DISABLE_TERMINAL_TITLE" = 1
    fi
    while IFS= read -r line || [ -n "$line" ]; do echo "$line"; done > "$HOME/in"
    read -r reply < "$HOME/reply"
    case "$reply" in
      wait) echo "$$" > "$HOME/pid"; exec /bin/sleep 20 ;;
      resistant)
        trap '' TERM HUP
        /bin/sleep 15 &
        echo "$$ $!" > "$HOME/pair"
        wait ;;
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
write("mcp", "[]")
local choice, approve, warning, conflict = 1, true, "", 1
vim.ui.select = function(items, _, cb) cb(items[choice]) end
vim.ui.input = function() error("AI questions must bypass shared input history") end
fn.confirm = function(_, buttons)
    if buttons:find("Resume") then return conflict end
    return approve and 2 or 1
end
vim.notify = function(msg) warning = msg end
local function keys(sequence)
    warning = ""
    api.nvim_feedkeys(vim.keycode(sequence), "mx", false)
    if vim.bo.filetype == "ai_prompt" then
        assert(not vim.bo.swapfile and not vim.bo.undofile and vim.bo.bufhidden == "wipe")
        vim.cmd.stopinsert()
        api.nvim_buf_set_lines(0, 0, -1, false, { "Explain or plan" })
        api.nvim_feedkeys(vim.keycode("<CR>"), "mx", false)
    end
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
for _, mode in ipairs({ "n", "x", "s", "o", "i", "t", "c" }) do
    assert(fn.maparg(" aw", mode) == "", mode)
end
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
if vim.env.AI_SHUTDOWN then
    write("reply", "resistant")
    keys(" ae")
    expect("Waiting")
    wait(function() return fn.getfsize(home .. "/pair") > 0 end)
    vim.cmd.qa({ bang = true })
end
write("reply", "Answer")
keys(" ae")
expect("Answer")
assert(read("in"):find("whole file") and read("in"):find("unsaved before"))
assert(read("log"):find("--sandbox read-only", 1, true))
assert(read("log"):find("--disable multi_agent_v2", 1, true))
assert(read("log"):find("agents.enabled=false", 1, true))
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
    -- Double Esc hides from typing mode and leaves the job running.
    keys(key)
    local hide = fn.maparg("<Esc><Esc>", "t", false, true)
    assert(hide.buffer == 1, "double Esc must hide only AI terminals")
    hide.callback()
    vim.cmd.stopinsert()
    assert(fn.bufwinid(buf) == -1 and fn.jobwait({ vim.b[buf].terminal_job_id }, 0)[1] == -1)
    return buf
end
write("mcp", '[{"name":"configured"}]')
keys(" ai")
assert(warning:find("MCP") and api.nvim_get_current_buf() == original)
write("mcp", "[]")
local agent = terminal(" ac", first)
local function layouts(buf)
    local width = vim.o.columns
    vim.o.columns = 160
    vim.cmd.vsplit()
    local origin, before = api.nvim_get_current_win(), api.nvim_list_wins()
    local id, log = vim.b[buf].terminal_job_id, read("log")
    local function check(side)
        local wins = fn.win_findbuf(buf)
        assert(#wins == 1 and #api.nvim_list_wins() == #before + 1)
        local config = api.nvim_win_get_config(wins[1])
        assert((config.relative == "") == side, vim.inspect(config))
        assert(side and config.width == 64 or not side and config.border ~= nil)
        assert(vim.b[buf].terminal_job_id == id and fn.jobwait({ id }, 0)[1] == -1)
        assert(vim.b[buf].ai_root == first and read("log") == log)
        assert(table.concat(lines(buf), "\n"):find("ready"))
    end
    keys(" ai")
    vim.cmd.stopinsert()
    check(false)
    for _ = 1, 3 do
        keys(" aw")
        check(true)
        keys(" aw")
        check(false)
    end
    keys("q")
    -- A hidden chat reopens in the other layout.
    keys(" aw")
    vim.cmd.stopinsert()
    check(true)
    keys("q")
    assert(api.nvim_get_current_win() == origin and vim.deep_equal(before, api.nvim_list_wins()))
    keys(" aa")
    vim.cmd.stopinsert()
    check(true)
    vim.cmd.close()
    assert(fn.bufwinid(buf) == -1)
    api.nvim_set_current_win(origin)
    vim.o.columns = 80
    keys(" ai")
    vim.cmd.stopinsert()
    keys(" aw")
    check(false)
    keys("q")
    vim.o.columns = 160
    keys(" aa")
    vim.cmd.stopinsert()
    check(true)
    api.nvim_set_current_win(origin)
    keys(" aw")
    check(false)
    assert(api.nvim_get_current_win() == origin)
    keys(" ai")
    assert(vim.deep_equal(before, api.nvim_list_wins()))
    preserved()
    vim.cmd.close()
    vim.o.columns = width
end
local chat = terminal(" ai", first)
assert(vim.b[chat].ai_root == first)
assert(read("log"):find("--sandbox workspace-write", 1, true))
local codex_chat = assert(read("log"):match("[^\n]*--sandbox workspace%-write[^\n]*"))
assert(not codex_chat:find("--disable shell_tool", 1, true))
layouts(chat)
assert(terminal(" aa", first) == chat and terminal(" ai", first) == chat)
assert(fn.maparg(" ai", "x") == "" and fn.maparg(" aa", "x") == "")
assert(agent ~= chat and terminal(" ac", first) == agent)
assert(read("log"):find(first .. " ", 1, true))
edit(second .. "/src/main.lua")
local other_chat = terminal(" ai", second)
assert(other_chat ~= chat)
keys(" aa")
vim.cmd.stopinsert()
keys(" ax")
wait(function() return fn.jobwait({ vim.b[other_chat].terminal_job_id }, 0)[1] ~= -1 end)
keys("q")
local other = terminal(" ac", second)
assert(other ~= agent)
-- Switching providers must stop only the writer for the current worktree.
local other_job = vim.b[other].terminal_job_id
choice, conflict = 2, 3
keys(" as")
keys(" ac")
wait(function() return fn.jobwait({ other_job }, 0)[1] ~= -1 end)
assert(fn.jobwait({ vim.b[agent].terminal_job_id }, 0)[1] == -1)
choice, conflict = 1, 1
keys(" as")
edit(path)
fn.writefile({ "tracked change" }, path)
fn.writefile({ "untracked contents" }, first .. "/extra")
keys(" ar")
assert(visible("+tracked change") and visible("?? extra") and not visible("untracked contents"))
assert(not visible("secret"))
keys("q")
vim.cmd("edit!") -- Refresh the fixture after the simulated external write.
choice = 2
keys(" as")
keys(" aa")
assert(warning:find("missing"), warning)
mock("claude")
keys(" ac")
assert(api.nvim_get_current_buf() == original and vim.b.terminal_job_id == nil)
conflict = 2
assert(terminal(" ac", first) == agent)
for _, version in ipairs({ "2.1.233", "unknown" }) do
    write("version", version)
    keys(" ai")
    assert(warning:find("version"), warning)
end
write("version", "2.1.290")
write("status", '{"loggedIn":true,"authMethod":"api_key"}')
keys(" aa")
assert(warning:find("unconfirmed"), warning)
write("status", '{"loggedIn":true,"authMethod":"claude.ai"}')
local claude = terminal(" aa", first)
assert(read("log"):find("--tools Read,Write,Edit,Glob,Grep,Bash --disable-slash-commands", 1, true))
layouts(claude)
assert(claude ~= chat and terminal(" ai", first) == claude)
choice = 1
write("reply", "Claude answer")
keys(" ae")
expect("Claude answer")
assert(read("log"):find("--strict-mcp-config", 1, true))
assert(read("log"):find('"autoContinueAtUsageLimit":false', 1, true))
assert(read("log"):find("--tools Read,Glob,Grep --disable-slash-commands -p --no-session-persistence", 1, true))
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
keys("q")
edit(dir .. "/saved")
local before = read("log")
keys(" ae")
assert(warning:find("Git") and read("log") == before, warning)
print("AI entry points passed")
