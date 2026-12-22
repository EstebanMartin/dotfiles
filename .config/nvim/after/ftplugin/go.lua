-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃ Alternate test file (<localleader>a)                                      ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
vim.keymap.set("n", "<localleader>a", function()
    -- _test.go -> .go, anything else -> _test.go
    local file = vim.api.nvim_buf_get_name(0)
    local is_test_file = file:find("_test%.go$") ~= nil
    local alternate = is_test_file and file:gsub("_test%.go$", ".go")
        or file:gsub("%.go$", "_test.go")
    vim.cmd.edit(alternate)
end, { buffer = true, desc = "Alternate test file" })

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃ Test coverage toggle (<localleader>c)                                     ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
local ns = vim.api.nvim_create_namespace("go_coverage")

vim.keymap.set("n", "<localleader>c", function()
    local buf = vim.api.nvim_get_current_buf()
    local marks = vim.api.nvim_buf_get_extmarks(buf, ns, 0, -1, {})
    local is_showing_coverage = #marks > 0
    if is_showing_coverage then
        vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1) -- on -> off
        return
    end
    local file = vim.fs.normalize(vim.api.nvim_buf_get_name(buf))
    local root = vim.fs.root(buf, "go.mod")
    if file == "" or not root then
        vim.notify("Not a file in a Go module", vim.log.levels.WARN)
        return
    end
    -- the profile names files by module path: github.com/user/repo/pkg/foo.go
    local module_line = vim.fn.readfile(root .. "/go.mod", "", 1)[1]
    local module_path = module_line:match("^module%s+(%S+)")
    local profile = vim.fn.tempname()

    vim.notify("Running go test with coverage...")
    vim.system(
        { "go", "test", "-coverprofile=" .. profile },
        { cwd = vim.fs.dirname(file), text = true },
        vim.schedule_wrap(function(result)
            if result.code ~= 0 then
                local output = result.stderr ~= "" and result.stderr
                    or result.stdout
                vim.notify("go test failed:\n" .. output, vim.log.levels.ERROR)
                return
            end
            local is_buffer_closed = not vim.api.nvim_buf_is_valid(buf)
            if is_buffer_closed then
                vim.fn.delete(profile) -- closed while the test ran
                return
            end

            local first_uncovered_line, has_coverage_data
            for _, row in ipairs(vim.fn.readfile(profile)) do
                local path, sl, sc, el, ec, count =
                    row:match("^(.-):(%d+)%.(%d+),(%d+)%.(%d+) %d+ (%d+)$")
                local in_module = path and path:sub(#module_path + 2)
                local is_this_file = in_module
                    and vim.fs.joinpath(root, in_module) == file
                if is_this_file then
                    local is_covered = count ~= "0"
                    has_coverage_data = true
                    vim.api.nvim_buf_set_extmark(buf, ns, sl - 1, sc - 1, {
                        end_row = el - 1,
                        end_col = ec - 1,
                        hl_group = is_covered and "DiffAdd" or "DiffDelete",
                        hl_mode = "combine", -- keep syntax colors
                        -- above treesitter, under diagnostics
                        priority = 200,
                    })
                    if not is_covered then
                        first_uncovered_line = first_uncovered_line
                            or tonumber(sl)
                    end
                end
            end
            vim.fn.delete(profile)
            if not has_coverage_data then
                vim.notify("No coverage for this file", vim.log.levels.WARN)
                return
            end
            if first_uncovered_line then
                vim.api.nvim_win_set_cursor(0, { first_uncovered_line, 0 })
            end
            local percent = result.stdout:match("coverage: ([%d.]+)%%")
            vim.notify(("Go coverage: %s%%"):format(percent or "?"))
        end)
    )
end, { buffer = true, desc = "Toggle test coverage" })

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃ Debug the service (<localleader>d)                                        ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
vim.keymap.set("n", "<localleader>d", function()
    local dap = require("dap")
    local root = vim.fs.root(0, ".git") or vim.fn.expand("%:p:h")
    local binary = vim.fs.basename(root) -- repo dir name = binary name
    -- -N disables optimizations, -l inlining: both required for dlv
    local command = ("go build -gcflags='all=-N -l' -o ./%s && ./%s")
        :format(binary, binary)
    local has_debug_target = vim.system({ "make", "-n", "debug" },
        { cwd = root }):wait().code == 0
    if has_debug_target then command = "make debug" end

    local timer, has_attached
    local polls = 0
    vim.cmd("botright new") -- full-width row below the code
    vim.fn.jobstart(command, {
        term = true,
        cwd = root,
        on_exit = function(_, code)
            vim.fn.timer_stop(timer)
            -- the service and the debug session end together
            if dap.session() then dap.terminate() end
            if not has_attached then
                vim.notify(("Debug: exited (code %d) before dlv attached")
                    :format(code), vim.log.levels.WARN)
            end
        end,
    })

    -- poll for the binary's pid every 500 ms, up to 2 min (cold build)
    timer = vim.fn.timer_start(500, function(t)
        local pid = tonumber(vim.fn.system({ "pgrep", "-x", binary }))
        if not pid then
            polls = polls + 1
            local is_last_poll = polls == 240
            if is_last_poll then -- say why nothing attached
                vim.notify(("Debug: no process %s after 2 min"):format(binary),
                    vim.log.levels.WARN)
            end
            return
        end
        vim.fn.timer_stop(t)
        has_attached = true
        -- kill the binary's own pid: jobstop only reaches the shell running
        -- make, which would leave the binary orphaned
        for _, event in ipairs({ "event_terminated", "disconnect" }) do
            dap.listeners.after[event]["go_debug"] = function()
                vim.uv.kill(pid, "sigterm")
            end
        end
        require("dap-view").open()
        vim.cmd("wincmd =") -- equal thirds: code, terminal, dap-view
        dap.run({
            type = "go",
            request = "attach",
            name = "Attach to " .. binary,
            mode = "local",
            processId = pid,
        })
    end, { ["repeat"] = 240 })
end, { buffer = true, desc = "Debug start" })

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃ Import a package (:Import, <localleader>i)                                ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
-- cached until the buffer changes, so each keystroke of a completion doesn't
-- ask gopls again
local cache = {}
local function known_packages(buf)
    local tick = vim.b[buf].changedtick
    if cache.tick == tick then return cache.packages end
    local client = vim.lsp.get_clients({ bufnr = buf, name = "gopls" })[1]
    if not client then return nil end
    local response = client:request_sync("workspace/executeCommand", {
        command = "gopls.list_known_packages",
        arguments = { { URI = vim.uri.from_buf(buf) } },
    }, 3000, buf)
    local result = response and response.result
    local packages = result and (result.Packages or result) -- by version
    if packages then cache = { tick = tick, packages = packages } end
    return packages
end

vim.api.nvim_buf_create_user_command(0, "Import", function(opts)
    local buf = vim.api.nvim_get_current_buf()
    local client = vim.lsp.get_clients({ bufnr = buf, name = "gopls" })[1]
    if not client then
        vim.notify("gopls is not attached", vim.log.levels.WARN)
        return
    end
    client:exec_cmd({
        title = "Add import",
        command = "gopls.add_import",
        arguments = { { URI = vim.uri.from_buf(buf), ImportPath = opts.args } },
    }, { bufnr = buf })
end, {
    nargs = 1,
    desc = "Import package",
    complete = function(arg_lead)
        local packages = known_packages(vim.api.nvim_get_current_buf())
        if not packages then return {} end
        if arg_lead == "" then return packages end
        return vim.fn.matchfuzzy(packages, arg_lead)
    end,
})

vim.keymap.set("n", "<localleader>i", ":Import <C-z>",
    { buffer = true, desc = "Import package" })

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃ Run the project (<localleader>r)                                          ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
vim.keymap.set("n", "<localleader>r", function()
    local root = vim.fs.root(0, ".git") or vim.fn.expand("%:p:h")
    local has_run_target = vim.system({ "make", "-n", "run" },
        { cwd = root }):wait().code == 0
    vim.cmd("botright new") -- full-width terminal row below the code
    vim.fn.jobstart(has_run_target and "make run" or "go run .", {
        term = true,
        cwd = root,
    })
end, { buffer = true, desc = "Run" })

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃ Run the package tests (<localleader>t)                                    ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
vim.keymap.set("n", "<localleader>t", function()
    -- native progress message, updated in place when the tests finish
    local progress = {
        kind = "progress",
        source = "go",
        title = "go test",
        status = "running",
    }
    progress.id = vim.api.nvim_echo({ { "Running..." } }, false, progress)

    vim.system(
        { "go", "test", "." },
        -- the file's own package, whatever Neovim's cwd is
        { cwd = vim.fn.expand("%:p:h"), text = true },
        vim.schedule_wrap(function(result)
            local did_pass = result.code == 0
            progress.status = did_pass and "success" or "failed"
            local message = did_pass and "All tests passed" or "Tests failed"
            vim.api.nvim_echo({ { message } }, false, progress)
            if did_pass then return end

            vim.cmd("belowright new")
            local output = result.stdout ~= "" and result.stdout
                or result.stderr
            -- a terminal buffer keeps the test runner's colors
            local terminal = vim.api.nvim_open_term(0, {})
            -- terminals expect \r\n line endings
            vim.fn.chansend(terminal, (output:gsub("\n", "\r\n")))
        end)
    )
end, { buffer = true, desc = "Go test" })
