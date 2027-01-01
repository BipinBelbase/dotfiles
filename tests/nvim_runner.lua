-- Exercise the real Space rr mapping and terminal in a clean Neovim instance.
local function run()
    local root = assert(vim.env.RUNNER_REPO)
    local directory = assert(vim.env.RUNNER_TEST_DIR)
    local scenario = assert(vim.env.RUNNER_SCENARIO)
    vim.g.mapleader = " "
    dofile(root .. "/stow/nvim/.config/nvim/lua/config/keymaps.lua")

    local file = directory .. "/runner.py"
    if scenario == "quoted" then
        file = directory .. "/O'Brien $(touch runner-injected).py"
    end
    local filetype = "python"
    local contents = { "print('runner-ok')" }
    if scenario == "compile" or scenario == "cpp" then
        filetype = scenario == "cpp" and "cpp" or "c"
        local stem = directory .. "/O'Brien $(touch runner-injected)"
        file = stem .. "." .. filetype
        vim.fn.writefile({ "keep this sibling" }, stem)
        contents = {
            "#include <stdio.h>",
            'int main(int argc, char **argv) { FILE *f = fopen("binary-path", "w");',
            'fputs(argv[0], f); fclose(f); puts("runner-ok"); return 0; }',
        }
    end
    if scenario == "dockerfile" or scenario == "make" then
        -- Print the arguments instead of building anything.
        vim.fn.mkdir(directory .. "/bin", "p")
        vim.fn.mkdir(directory .. "/My API", "p")
        local tool = scenario == "make" and "make" or "docker"
        vim.fn.writefile({ "#!/bin/sh", 'printf "%s\\n" "$@" >"' .. directory .. '/args"', "echo runner-ok" }, directory .. "/bin/" .. tool)
        vim.fn.setfperm(directory .. "/bin/" .. tool, "rwxr-xr-x")
        vim.env.PATH = directory .. "/bin:" .. vim.env.PATH
        file = directory .. "/My API/" .. (scenario == "make" and "Makefile" or "Dockerfile")
        filetype = scenario
        contents = { "" }
    end
    if scenario == "uv" or scenario == "venv" then
        -- Fake interpreters print their name, so the test needs no network.
        local project = directory .. "/project"
        file = project .. "/src/app.py"
        vim.fn.mkdir(project .. "/src", "p")
        vim.fn.mkdir(project .. "/.venv/bin", "p")
        vim.fn.mkdir(directory .. "/bin", "p")
        local function fake(path, name)
            vim.fn.writefile({ "#!/bin/sh", 'echo "' .. name .. ' runner-ok $*"' }, path)
            vim.fn.setfperm(path, "rwxr-xr-x")
        end
        fake(directory .. "/bin/uv", "used-uv")
        fake(project .. "/.venv/bin/python", "used-venv")
        vim.env.PATH = directory .. "/bin:" .. vim.env.PATH
        if scenario == "uv" then
            vim.fn.writefile({}, project .. "/uv.lock")
        end
    end
    vim.fn.writefile(contents, file)
    vim.cmd.edit(vim.fn.fnameescape(file))
    vim.bo.filetype = filetype
    local editor = vim.api.nvim_get_current_win()

    vim.api.nvim_feedkeys(" rr", "mx", false)
    local float = vim.api.nvim_get_current_win()
    assert(float ~= editor and vim.api.nvim_win_get_config(float).relative == "editor", "runner did not open float")
    local buffer = vim.api.nvim_get_current_buf()
    assert(vim.fn.wait(5000, function()
        local lines = vim.api.nvim_buf_get_lines(buffer, 0, -1, false)
        return table.concat(lines, "\n"):find("runner-ok", 1, true) ~= nil
    end) == 0, "runner did not print expected output: " .. table.concat(vim.api.nvim_buf_get_lines(buffer, 0, -1, false), "\n"))
    if scenario == "uv" or scenario == "venv" then
        local output = table.concat(vim.api.nvim_buf_get_lines(buffer, 0, -1, false), "\n")
        assert(output:find("used-" .. scenario, 1, true), "wrong Python environment: " .. output)
    end
    if scenario == "dockerfile" or scenario == "make" then
        local folder = directory .. "/My API"
        local expected = scenario == "make" and { "-C", folder, "-f", file }
            or { "build", "-t", "my-api", "-f", file, folder }
        assert(vim.deep_equal(vim.fn.readfile(directory .. "/args"), expected), "wrong arguments")
    end
    assert(vim.fn.filereadable(directory .. "/runner-injected") == 0, "filename executed shell substitution")

    if filetype == "c" or filetype == "cpp" then
        local stem = vim.fn.fnamemodify(file, ":r")
        assert(vim.deep_equal(vim.fn.readfile(stem), { "keep this sibling" }), "runner overwrote a sibling")
        local binary = vim.fn.readfile(directory .. "/binary-path")[1]
        assert(not vim.startswith(binary, directory .. "/"), "binary in project")
        assert(vim.wait(3000, function() return vim.uv.fs_stat(binary) == nil end), "binary left behind")
    end

    if scenario == "close" then
        vim.cmd("stopinsert")
        vim.api.nvim_feedkeys("q", "mx", false)
        assert(not vim.api.nvim_win_is_valid(float), "normal-mode q did not close the runner float")
        assert(vim.api.nvim_get_current_win() == editor, "q did not return to the editor")
    end
end

local ok, err = xpcall(run, debug.traceback)
if not ok then
    io.stderr:write(err .. "\n")
    vim.cmd("cquit")
end
vim.cmd("qa!")
