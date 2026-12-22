-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃ Startup time                                                              ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
-- required first in init.lua: the clock must start before anything loads
local start = vim.uv.hrtime()

vim.api.nvim_create_autocmd("UIEnter", {
    -- after init.lua, plugin/ and the first redraw; vim.schedule work is not
    -- counted
    desc = "Show the startup time",
    once = true,
    callback = function()
        local elapsed_ms = (vim.uv.hrtime() - start) / 1e6
        vim.notify(("Startup: %.0f ms"):format(elapsed_ms))
    end,
})

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃ Yank highlight                                                            ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
vim.api.nvim_create_autocmd({ "TextYankPost", "TextPutPost" }, {
    desc = "Briefly highlight yanked and pasted text",
    callback = function() vim.hl.hl_op() end,
})

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃ Terminals: start in insert mode                                           ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
vim.api.nvim_create_autocmd({ "TermOpen", "BufEnter" }, {
    desc = "Enter insert mode in terminals that run a process",
    callback = function(ev)
        local is_terminal = vim.bo[ev.buf].buftype == "terminal"
        -- nvim_open_term output (failed tests) has no job: stay in normal
        -- mode there, so you can scroll and copy
        local runs_a_process = vim.b[ev.buf].terminal_job_pid ~= nil
        if is_terminal and runs_a_process then
            vim.cmd.startinsert()
        end
    end,
})

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃ :grep: quiet, and show the results                                        ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
-- plain :grep echoes the rg command and its output in a pager
vim.cmd([[cnoreabbrev <expr> grep
    \ getcmdtype() == ':' && getcmdline() ==# 'grep' ? 'silent grep' : 'grep']])
vim.api.nvim_create_autocmd("QuickFixCmdPost", {
    pattern = "grep",
    desc = "Open the quickfix window after :grep, warn when it was cut",
    callback = function()
        vim.cmd.cwindow()
        -- opt.lua keeps only the first grep_limit matches
        local was_cut = vim.fn.getqflist({ size = 1 }).size >= vim.g.grep_limit
        if was_cut then
            vim.notify(("Only the first %d matches: narrow the pattern")
                :format(vim.g.grep_limit), vim.log.levels.WARN)
        end
    end,
})

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃ Cmdline autocompletion                                                    ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
-- suggestions appear while typing, not only on <Tab> (see wildmode in opt.lua)
vim.api.nvim_create_autocmd("CmdlineChanged", {
    pattern = { ":", "/", "?" },
    desc = "Cmdline autocompletion",
    callback = function()
        -- a grep pattern is text, not a file name: completing it only lags
        local is_grep = vim.fn.getcmdline():match("^%s*%a* *grep ") ~= nil
        if is_grep then return end
        vim.fn.wildtrigger()
    end,
})

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃ LSP completion: the client's own, triggered by every letter you type      ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
vim.api.nvim_create_autocmd("LspAttach", {
    desc = "Enable LSP completion on every identifier character",
    callback = function(ev)
        local client = assert(vim.lsp.get_client_by_id(ev.data.client_id))
        local provider = client.server_capabilities.completionProvider
        if not provider then return end
        -- autotrigger only fires on these (gopls: "."): add the identifier
        -- characters so every keystroke asks the server again and the menu
        -- stays fresh. Not the space: a list fetched there goes stale
        local triggers = provider.triggerCharacters or {}
        -- one client attaches to many buffers: extend the list only once
        local is_extended = vim.list_contains(triggers, "a")
        local identifier_chars =
        "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_"
        if not is_extended then
            for char in identifier_chars:gmatch(".") do
                table.insert(triggers, char)
            end
        end
        provider.triggerCharacters = triggers
        vim.lsp.completion.enable(true, client.id, ev.buf, {
            autotrigger = true,
        })
    end,
})

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃ LSP progress                                                              ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
-- Neovim shows no LSP progress itself: forward each task (gopls "Loading
-- packages") as a native progress message, which ui2 updates in place
vim.api.nvim_create_autocmd("LspProgress", {
    desc = "Show LSP loading progress",
    callback = function(ev)
        local task = ev.data.params.value
        local is_a_task = type(task) == "table" and task.kind
        if not is_a_task then return end

        local client = vim.lsp.get_client_by_id(ev.data.client_id)
        local title = task.title or ""
        local is_finished = task.kind == "end"
        local text = vim.trim(title .. " " .. (task.message or ""))
        vim.api.nvim_echo({ { text } }, false, {
            -- keyed by title, not token: servers like lua_ls run several
            -- tasks with the same title, which would show as duplicates
            id = ("lsp.%d.%s"):format(ev.data.client_id, title),
            kind = "progress",
            source = "vim.lsp",
            title = client and client.name or "lsp",
            status = is_finished and "success" or "running",
            percent = task.percentage,
        })
    end,
})

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃ On save: organize imports, then format                                    ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
vim.api.nvim_create_autocmd("BufWritePre", {
    desc = "Organize imports, then format, with the LSP",
    callback = function(ev)
        -- servers with willSaveWaitUntil are handled by Neovim; gopls needs
        -- this
        local method = "textDocument/codeAction"
        local clients = vim.lsp.get_clients({ bufnr = ev.buf, method = method })
        for _, client in ipairs(clients) do
            local encoding = client.offset_encoding
            local context = {
                -- adds missing imports and drops unused ones
                only = { "source.organizeImports" },
                diagnostics = {},
            }
            local params = vim.tbl_extend(
                "error",
                vim.lsp.util.make_range_params(0, encoding),
                { context = context }
            )
            local response = client:request_sync(method, params, 1000, ev.buf)
            for _, action in ipairs(response and response.result or {}) do
                -- lua_ls ignores `only` and returns refactors for the cursor
                -- (e.g. swap arguments): applying those mangles the buffer
                local is_organize = vim.startswith(
                    action.kind or "", "source.organizeImports"
                )
                if is_organize and action.edit then
                    vim.lsp.util.apply_workspace_edit(action.edit, encoding)
                end
                if is_organize and action.command then
                    client:exec_cmd(action.command, { bufnr = ev.buf })
                end
            end
        end

        -- after the imports, so the formatter sees the final ones
        local formatters = vim.lsp.get_clients({
            bufnr = ev.buf,
            method = "textDocument/formatting",
        })
        -- without it, saving a non-LSP buffer says "no matching language
        -- servers"
        local has_formatter = #formatters > 0
        if has_formatter then
            vim.lsp.buf.format({ bufnr = ev.buf, timeout_ms = 2000 })
        end
    end,
})
