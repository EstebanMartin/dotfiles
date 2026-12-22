-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃ Helpers                                                                   ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
-- jq-style path of a node ("." for the root); walks up from the node, so it is
-- fast whatever the file size
local function json_path(node)
    local buffer = vim.api.nvim_get_current_buf()
    local path = ""
    while node do
        local parent = node:parent()
        local is_pair = node:type() == "pair"
        local is_array_item = parent and parent:type() == "array"
        local key = is_pair and node:field("key")[1]
        if key then
            local key_text = vim.treesitter.get_node_text(key, buffer)
            path = "." .. key_text:gsub('^"(.-)"$', "%1") .. path
        elseif is_array_item then
            local index, sibling = 0, node:prev_named_sibling()
            while sibling do -- index = number of named siblings before it
                index, sibling = index + 1, sibling:prev_named_sibling()
            end
            path = ("[%d]"):format(index) .. path
        end
        node = parent
    end
    return path == "" and "." or path
end

-- nil when the parser is not installed: warn, unless is_quiet (the winbar
-- calls this on every cursor move). get_node and queries only read trees that
-- are already parsed, hence the parse() here
local function json_parser(is_quiet)
    local parser = vim.treesitter.get_parser(0, "json", { error = false })
    if parser then
        parser:parse()
    elseif not is_quiet then
        vim.notify("No json parser: run :TSInstall json", vim.log.levels.WARN)
    end
    return parser
end

-- every path in the buffer with its line, in document order; cached until the
-- buffer changes, so each keystroke of a completion doesn't rescan the file
local cache = {}
local function json_items(parser)
    local tick = vim.b.changedtick
    if cache.tick == tick then return cache.items end
    local tree_root = parser:parse()[1]:root()
    local query =
        vim.treesitter.query.parse("json", "[(pair) @n (array (_) @n)]")
    local items = {}
    for _, node in query:iter_captures(tree_root, 0) do
        items[#items + 1] = { label = json_path(node), lnum = node:range() + 1 }
    end
    cache = { tick = tick, items = items }
    return items
end

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃ Winbar: the path under the cursor, always visible                         ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
vim.api.nvim_create_autocmd({ "CursorMoved", "BufWinEnter" }, {
    buffer = 0,
    group = vim.api.nvim_create_augroup("json_winbar" .. vim.fn.bufnr(), {}),
    desc = "Show the JSON path under the cursor in the winbar",
    callback = function()
        if not json_parser(true) then return end -- no parser: empty winbar
        local path = json_path(vim.treesitter.get_node())
        -- the winbar is a statusline format string: escape any "%"
        vim.wo[0][0].winbar = " " .. path:gsub("%%", "%%%%")
    end,
})

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃ Jump to a path (:Jump, <localleader>j)                                    ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
vim.api.nvim_buf_create_user_command(0, "Jump", function(opts)
    local parser = json_parser()
    if not parser then return end
    local wanted = opts.args
    for _, item in ipairs(json_items(parser)) do
        if item.label == wanted then
            vim.api.nvim_win_set_cursor(0, { item.lnum, 0 })
            vim.cmd("normal! zz")
            return
        end
    end
    vim.notify("No JSON path: " .. wanted, vim.log.levels.WARN)
end, {
    nargs = "+",
    desc = "Jump to JSON path",
    complete = function(arg_lead)
        local parser = json_parser(true)
        if not parser then return {} end
        local items = json_items(parser)
        if cache.labels_tick ~= cache.tick then
            cache.labels = vim.tbl_map(function(i) return i.label end, items)
            cache.labels_tick = cache.tick
        end
        local labels = cache.labels
        if arg_lead == "" then return labels end
        return vim.fn.matchfuzzy(labels, arg_lead)
    end,
})

vim.keymap.set("n", "<localleader>j", ":Jump <C-z>",
    { buffer = true, desc = "Jump to JSON path" })

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃ Fix loose JSON (gq, <localleader>f)                                       ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
-- works on any motion or selection: `gqip`, `gqG`
vim.opt_local.formatprg = "fixjson"

-- repairs unquoted keys, single quotes, trailing commas and comments
-- (needs the fixjson binary)
vim.keymap.set("n", "<localleader>f", function()
    local view = vim.fn.winsaveview() -- keep cursor and scroll position
    local text = table.concat(vim.api.nvim_buf_get_lines(0, 0, -1, false), "\n")
    -- terminals hard-wrap copied JSON in the middle of tokens: join first
    text = text:gsub("(%S)\n(%S)", "%1%2")
    local fixjson = vim.system({ "fixjson" }, { stdin = text, text = true })
    local result = fixjson:wait()
    local did_fail = result.code ~= 0
    if did_fail then
        vim.notify(result.stderr, vim.log.levels.ERROR)
        return
    end
    local fixed = vim.split(result.stdout, "\n", { trimempty = true })
    vim.api.nvim_buf_set_lines(0, 0, -1, false, fixed)
    vim.fn.winrestview(view)
end, { buffer = true, desc = "Fix loose JSON" })

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃ Yank the path (<localleader>yp)                                           ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
vim.keymap.set("n", "<localleader>yp", function()
    if not json_parser() then return end
    local path = json_path(vim.treesitter.get_node())
    vim.fn.setreg("+", path)
    vim.notify("Copied: " .. path)
end, { buffer = true, desc = "Copy JSON path" })

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃ Yank the value (<localleader>yv)                                          ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
-- the value of the pair (or array item) that the path points at
vim.keymap.set("n", "<localleader>yv", function()
    if not json_parser() then return end
    local node = vim.treesitter.get_node()
    while node do
        local parent = node:parent()
        local is_pair = node:type() == "pair"
        local is_array_item = parent and parent:type() == "array"
        if is_pair then
            node = node:field("value")[1]
            break
        elseif is_array_item then
            break
        end
        node = parent
    end
    if not node then
        vim.notify("No value at cursor (this is the root)", vim.log.levels.WARN)
        return
    end
    local text = vim.treesitter.get_node_text(node, 0)
    vim.fn.setreg("+", text)
    vim.notify("Copied: " .. text:gsub("%s+", " "):sub(1, 60))
end, { buffer = true, desc = "Copy JSON value" })
