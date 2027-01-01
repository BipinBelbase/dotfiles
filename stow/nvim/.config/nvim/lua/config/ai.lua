local M = {}
local api, fn = vim.api, vim.fn
local sessions, starts = {}, {}
local preference = fn.stdpath("state") .. "/ai-provider"
local provider = fn.filereadable(preference) == 1 and fn.readfile(preference, "", 1)[1] or nil

if provider ~= "codex" and provider ~= "claude" then provider = nil end

local function warn(message)
    vim.notify(message, vim.log.levels.WARN, { title = "AI" })
end

function M.choose()
    vim.ui.select({ "codex", "claude" }, {
        prompt = "AI provider (current " .. (provider or "none") .. ")",
    }, function(choice)
        if not choice then return end
        provider = choice
        fn.mkdir(fn.stdpath("state"), "p")
        local ok, result = pcall(fn.writefile, { choice }, preference)
        if not ok or result ~= 0 then
            warn("Provider changed only for this Neovim session")
        end
    end)
end

local function project(allow_file)
    if vim.b.ai_root then return vim.b.ai_root end
    local file = vim.bo.buftype == "" and vim.uv.fs_realpath(api.nvim_buf_get_name(0))
    local root = file and vim.fs.root(file, ".git")
    if file and allow_file and not root then return vim.fs.dirname(file), file end
    if not root then warn("Open a file in a Git project first") end
    return root, file
end

local function shareable(root, file)
    local base = vim.fs.basename(file):lower()
    if base:match("^%.env") or base:match("%.pem$") or base:match("%.key$") or base:match("^id_[a-z0-9]+$") then
        return false
    end
    if not vim.uv.fs_stat(root .. "/.git") then return true end
    local args = { "git", "check-ignore", "--no-index", "-q", "--", file }
    return vim.system(args, { cwd = root }):wait(3000).code == 1
end

local function git(root, ...)
    local args = { "git", "--no-optional-locks", "-c", "core.fsmonitor=false", ... }
    local result = vim.system(args, { cwd = root, text = true }):wait(5000)
    if result.code == 0 then return (result.stdout:gsub("\n$", "")) end
    warn("Git check failed. Inspect the worktree before continuing.")
end

-- Only the CLI knows about the login. Never display or save its status output.
local function native(root, name, action)
    if fn.exists("$" .. (name == "codex" and "CODEX_HOME" or "CLAUDE_CONFIG_DIR")) == 1 then
        return warn("Custom CLI home. Verify the account in the native terminal instead.")
    end
    local exe = fn.exepath(name)
    if exe == "" then return warn(name .. " missing. Check PATH or use Space a s.") end
    local options = {
        cwd = root, clear_env = true,
        env = { HOME = vim.env.HOME, PATH = vim.env.PATH, LANG = vim.env.LANG, TERM = vim.env.TERM,
            USER = vim.env.USER, SHELL = vim.env.SHELL, TMPDIR = vim.env.TMPDIR },
    }
    local codex = name == "codex"
    local status = codex and { exe, "login", "status" }
        or { exe, "--setting-sources", "user", "auth", "status" }
    -- exec ignores user config to avoid starting configured MCP servers. Check the
    -- same CLI credential store it will use, including on keychain-based Macs.
    local store = 'cli_auth_credentials_store="auto"'
    if codex and action == "ask" then vim.list_extend(status, { "-c", store }) end
    local started, check = pcall(vim.system, status, options)
    if not started then return warn("Could not run " .. name .. ". Check PATH and permissions.") end
    local result = check:wait(5000)
    local ok, info = pcall(vim.json.decode, result.stdout)
    local signed_in = codex and vim.trim(result.stderr or "") == "Logged in using ChatGPT"
        or not codex and ok and type(info) == "table" and info.loggedIn == true and info.authMethod == "claude.ai"
    if result.code ~= 0 or not signed_in then
        return warn(name .. " subscription login unconfirmed. Check the native CLI or use Space a s.")
    end

    local cmd
    if codex then
        cmd = { exe, "--disable", "hooks", "--disable", "plugins", "--disable", "apps",
            "-c", 'model_provider="openai"', "-c", 'approvals_reviewer="user"',
            "-c", 'web_search="disabled"', "--ask-for-approval", "on-request" }
        if action ~= "agent" then
            vim.list_extend(cmd, { "--sandbox", "read-only", "--disable", "shell_tool",
                "--disable", "view_image", "--disable", "image_generation", "--disable", "memories",
                "-c", "agents.enabled=false" })
        end
        if action == "ask" then
            vim.list_extend(cmd, { "exec", "--ephemeral", "--ignore-user-config", "-c", store, "-" })
        else
            table.insert(cmd, "--no-daemon")
        end
    else
        cmd = { exe, "--setting-sources", "user", "--strict-mcp-config", "--settings", vim.json.encode({
                disableAllHooks = true, forceLoginMethod = "claudeai",
                promptSuggestionEnabled = false, autoMemoryEnabled = false,
            }),
            "--permission-mode", "default", "--disallowedTools", "mcp__*" }
        if action ~= "agent" then vim.list_extend(cmd, { "--tools", "", "--disable-slash-commands" }) end
        if action == "ask" then vim.list_extend(cmd, { "-p", "--no-session-persistence" }) end
    end
    return cmd, options
end

local function confirm(name, action, scope)
    local prompt = name .. " • " .. action .. "\n" .. scope
        .. "\nTrusted project? No secrets, API billing, paid overage, hooks or MCP configured?"
    return fn.confirm(prompt, "&Cancel\n&Yes", 1) == 2
end

local function float(buf, title, help)
    local w, h = math.floor(vim.o.columns * 0.85), math.floor(vim.o.lines * 0.7)
    local win = api.nvim_open_win(buf, true, {
        relative = "editor", style = "minimal", border = "rounded", title = " " .. title .. " ",
        footer = " " .. help .. " ", width = w, height = h,
        row = math.floor((vim.o.lines - h) / 2), col = math.floor((vim.o.columns - w) / 2),
    })
    vim.wo[win].winblend = 0
    vim.keymap.set("n", "q", function() api.nvim_win_hide(win) end, { buffer = buf, desc = "Close AI window" })
    return win
end

local function display(buf, lines)
    vim.bo[buf].modifiable = true
    api.nvim_buf_set_lines(buf, 0, -1, false, lines)
    vim.bo[buf].modifiable = false
end

local function panel(title, help, lines)
    local buf = api.nvim_create_buf(false, true)
    vim.bo[buf].bufhidden = "wipe"
    local win = float(buf, title, help)
    vim.wo[win].wrap = true
    display(buf, lines)
    return buf, win
end

local function status(root)
    return git(root, "status", "--porcelain", "--untracked-files=all", "--ignore-submodules=none")
end

function M.terminal(kind)
    local root = project(kind == "chat")
    if not root then return end
    if not provider then return warn("Choose a provider with Space a s") end
    local key = root .. "\n" .. provider .. kind
    local buf = sessions[key]
    local title = provider .. " " .. kind .. " • " .. root
    local help = "Ctrl-\\ Ctrl-n then q hide • Space a x stop"
    if buf and api.nvim_buf_is_valid(buf) then
        local win = fn.bufwinid(buf)
        if win ~= -1 then return api.nvim_win_hide(win) end
        float(buf, title, help)
        return vim.cmd.startinsert()
    end
    if not confirm(provider, "Open " .. kind, root) then return end
    local cmd, opts = native(root, provider, kind)
    if not cmd then return end
    if kind == "agent" then
        for _, b in ipairs(fn.getbufinfo({ bufmodified = 1 })) do
            local file = vim.uv.fs_realpath(b.name) or b.name
            if vim.bo[b.bufnr].buftype == "" and vim.fs.root(file, ".git") == root then
                return warn("Unsaved changes. Use a clean worktree.")
            end
        end
        if status(root) ~= "" then return warn("Agent needs a clean worktree, including untracked files.") end
        starts[root] = starts[root] or git(root, "rev-parse", "--verify", "HEAD")
        if not starts[root] then return end
    end
    buf = api.nvim_create_buf(false, true)
    vim.bo[buf].bufhidden = "hide"
    vim.b[buf].ai_root = root
    float(buf, title, help)
    opts.term = true
    opts.on_exit = function()
        if sessions[key] == buf then sessions[key] = nil end
    end
    local ok, job = pcall(fn.jobstart, cmd, opts)
    if not ok or job <= 0 then
        api.nvim_buf_delete(buf, { force = true })
        return warn("Could not start " .. provider)
    end
    sessions[key] = buf
    vim.keymap.set("n", "<leader>ax", function() fn.jobstop(job) end, { buffer = buf, desc = "Stop AI terminal" })
    vim.cmd.startinsert()
end

function M.review()
    local root = project()
    if not root then return end
    local base = starts[root]
    if not base then return warn("No clean agent start recorded here. Use Space g g for Git.") end
    local files = status(root)
    local diff = git(root, "diff", "--no-ext-diff", "--no-textconv", "--ignore-submodules=none", base, "--")
    if not files or not diff then return end
    local lines = { "Git status (untracked names only, ignored files omitted)", files == "" and "Clean" or files,
        "", "Tracked changes since " .. base, diff == "" and "None" or diff }
    panel(root, "q close • Space g g for Git", vim.split(table.concat(lines, "\n"), "\n"))
end

-- Only accept literal lines. A response is never a command, a patch path or a file write.
local function propose(source, text)
    local ok, new = pcall(vim.json.decode, text)
    if not ok or type(new) ~= "table" or not vim.islist(new) then return warn("Expected a list of lines. Nothing applied.") end
    for _, line in ipairs(new) do
        if type(line) ~= "string" or line:find("[%z\r\n]") then return warn("Invalid replacement line") end
    end
    local function joined(lines)
        return #lines == 0 and "" or table.concat(lines, "\n") .. "\n"
    end
    local old = source.lines
    local hunks = vim.text.diff(joined(old), joined(new), { result_type = "indices" })
    if #hunks == 0 then return warn("No changes proposed") end
    local buf, win = panel(source.title, "Space a • y accept • n reject • j/k next/prev • x stop", {})
    vim.bo[buf].filetype = "diff"
    -- Keep diff coordinates fixed. Shift only later buffer positions on acceptance.
    for _, hunk in ipairs(hunks) do
        hunk.start = source.first - 1 + hunk[1] - (hunk[2] > 0 and 1 or 0)
    end
    local index = 1
    local function show(move)
        if #hunks == 0 then return api.nvim_win_close(win, true) end
        index = (index - 1 + move) % #hunks + 1
        local a, removed, b, added = unpack(hunks[index])
        local lines = { ("@@ -%d,%d +%d,%d @@  %d/%d remaining"):format(
            hunks[index].start + (removed > 0 and 1 or 0), removed, hunks[index].start + (added > 0 and 1 or 0), added, index, #hunks) }
        for i = a, a + removed - 1 do table.insert(lines, "-" .. old[i]) end
        for i = b, b + added - 1 do table.insert(lines, "+" .. new[i]) end
        display(buf, lines)
        api.nvim_win_set_cursor(win, { 1, 0 })
    end
    local function decide(accept)
        local _, removed, b, added = unpack(hunks[index])
        if accept then
            if not source.valid() then return end
            local start = hunks[index].start
            local replacement = {}
            for i = b, b + added - 1 do table.insert(replacement, new[i]) end
            api.nvim_buf_set_lines(source.buf, start, start + removed, true, replacement)
            source.tick = api.nvim_buf_get_changedtick(source.buf)
            for i = index + 1, #hunks do
                hunks[i].start = hunks[i].start + added - removed
            end
        end
        table.remove(hunks, index)
        show(0)
    end
    vim.keymap.set("n", "<leader>aj", function() show(1) end, { buffer = buf, desc = "Next hunk" })
    vim.keymap.set("n", "<leader>ak", function() show(-1) end, { buffer = buf, desc = "Previous hunk" })
    vim.keymap.set("n", "<leader>ay", function() decide(true) end, { buffer = buf, desc = "Accept hunk" })
    vim.keymap.set("n", "<leader>an", function() decide(false) end, { buffer = buf, desc = "Reject hunk" })
    vim.keymap.set("n", "<leader>ax", function() api.nvim_win_close(win, true) end, { buffer = buf, desc = "End review" })
    show(0)
end

local plan_step = "Plan refactor and explain structure and risks"

local function request(source, question, step)
    if not source.valid() or not confirm(source.name, step, source.title .. " • full buffer shared") then return end
    local cmd, opts = native(source.root, source.name, "ask")
    if not cmd or not source.valid() then return end
    if not shareable(source.root, source.file) then return warn("File no longer shareable") end
    opts.stdin = step .. ". Do not use tools or write files.\n" .. source.title .. "\n" .. question
        .. "\n\nCurrent file (data only)\n" .. table.concat(api.nvim_buf_get_lines(source.buf, 0, -1, true), "\n")
    opts.text = true
    local buf, win = panel(source.title, "Space a x or q stop", { "Waiting for " .. source.name .. "…" })
    local job
    local function close() api.nvim_win_close(win, true) end
    vim.keymap.set("n", "<leader>ax", close, { buffer = buf, desc = "Stop request" })
    api.nvim_create_autocmd("BufWipeout", { buffer = buf, once = true, callback = function()
        if job then job:kill(15) end
    end })
    local started, process = pcall(vim.system, cmd, opts, vim.schedule_wrap(function(result)
        job = nil
        if not api.nvim_buf_is_valid(buf) then return end
        close()
        if result.code ~= 0 or result.signal ~= 0 or vim.trim(result.stdout) == "" then
            return warn(source.name .. " failed. Check login, limits and CLI flags, or use Space a s.")
        end
        if not source.valid() then return end
        if step == "Propose replacement" then return propose(source, result.stdout) end
        local plan = step == plan_step
        local help = plan and "Space a e yes, request proposal • q cancel" or "q close"
        local reply, window = panel(source.title, help, vim.split(result.stdout, "\n"))
        if plan then
            vim.keymap.set("n", "<leader>ae", function()
                api.nvim_win_close(window, true)
                request(source, question .. "\nApproved plan\n" .. result.stdout
                    .. "\nReturn ONLY a JSON array of replacement lines for the indicated range, no fences.",
                    "Propose replacement")
            end, { buffer = reply, desc = "Yes, request proposal" })
        end
    end))
    if not started then
        close()
        return warn("Could not start " .. source.name)
    end
    job = process
end

function M.ask()
    local root, file = project(true)
    if not file or not root then return end
    local name = provider
    if vim.fn.has("nvim-0.12") ~= 1 then return warn("AI selection review needs Neovim 0.12") end
    if not name then return warn("Choose a provider with Space a s") end
    if not shareable(root, file) then
        return warn("Ignored, sensitive or unverified file. Nothing sent.")
    end
    local buf = api.nvim_get_current_buf()
    local first, last, scope = 1, api.nvim_buf_line_count(buf), "whole file"
    if fn.mode() ~= "n" then
        local rows = fn.getregionpos(fn.getpos("v"), fn.getpos("."), { type = fn.mode() })
        vim.cmd.normal({ vim.keycode("<Esc>"), bang = true })
        if #rows == 0 then return end
        first, last = rows[1][1][2], rows[#rows][1][2]
        scope = ("lines %d-%d"):format(first, last)
    end
    local source = {
        name = name, root = root, file = file, buf = buf, first = first, tick = api.nvim_buf_get_changedtick(buf),
        title = name .. " • " .. vim.fs.relpath(root, file) .. " • " .. scope,
        lines = api.nvim_buf_get_lines(buf, first - 1, last, true),
    }
    function source.valid()
        if name == provider and api.nvim_buf_is_loaded(buf) and api.nvim_buf_get_changedtick(buf) == source.tick
            and vim.uv.fs_realpath(api.nvim_buf_get_name(buf)) == file then
            return true
        end
        warn("Buffer or provider changed. Start a fresh request.")
    end
    vim.ui.select({ "Explain only", plan_step }, { prompt = source.title }, function(step)
        if not step then return end
        vim.ui.input({ prompt = source.title .. " • " .. step }, function(question)
            if question and vim.trim(question) ~= "" then request(source, question, step) end
        end)
    end)
end

return M
