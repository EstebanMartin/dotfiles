-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃ Helpers                                                                   ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
-- jq-style path of a node ("." for the root); walks up from the node, so it is
-- fast whatever the file size
local function yaml_path(node)
    local buffer = vim.api.nvim_get_current_buf()
    local path = ""
    while node do
        local is_pair = node:type() == "block_mapping_pair"
        local is_sequence_item = node:type() == "block_sequence_item"
        local key = is_pair and node:field("key")[1]
        if key then
            local key_text = vim.treesitter.get_node_text(key, buffer)
            path = "." .. key_text:gsub('^["\']?(.-)["\']?$', "%1") .. path
        elseif is_sequence_item then
            local index, sibling = 0, node:prev_named_sibling()
            while sibling do -- index = number of items before it (not comments)
                if sibling:type() == node:type() then index = index + 1 end
                sibling = sibling:prev_named_sibling()
            end
            path = ("[%d]"):format(index) .. path
        end
        node = node:parent()
    end
    return path == "" and "." or path
end

-- nil when the parser is not installed: warn, unless is_quiet (the winbar
-- calls this on every cursor move). get_node and queries only read trees that
-- are already parsed, hence the parse() here
local function yaml_parser(is_quiet)
    local parser = vim.treesitter.get_parser(0, "yaml", { error = false })
    if parser then
        parser:parse()
    elseif not is_quiet then
        vim.notify("No yaml parser: run :TSInstall yaml", vim.log.levels.WARN)
    end
    return parser
end

-- every path in the buffer with its line, in document order; cached until the
-- buffer changes, so each keystroke of a completion doesn't rescan the file
local cache = {}
local function yaml_items(parser)
    local tick = vim.b.changedtick
    if cache.tick == tick then return cache.items end
    local tree_root = parser:parse()[1]:root()
    local query = vim.treesitter.query.parse(
        "yaml", "[(block_mapping_pair) @n (block_sequence_item) @n]"
    )
    local items = {}
    for _, node in query:iter_captures(tree_root, 0) do
        items[#items + 1] = { label = yaml_path(node), lnum = node:range() + 1 }
    end
    cache = { tick = tick, items = items }
    return items
end

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃ Winbar: the path under the cursor, always visible                         ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
vim.api.nvim_create_autocmd({ "CursorMoved", "BufWinEnter" }, {
    buffer = 0,
    group = vim.api.nvim_create_augroup("yaml_winbar" .. vim.fn.bufnr(), {}),
    desc = "Show the YAML path under the cursor in the winbar",
    callback = function()
        if not yaml_parser(true) then return end -- no parser: empty winbar
        local path = yaml_path(vim.treesitter.get_node())
        -- the winbar is a statusline format string: escape any "%"
        vim.wo[0][0].winbar = " " .. path:gsub("%%", "%%%%")
    end,
})

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃ Jump to a path (:Jump, <localleader>j)                                    ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
vim.api.nvim_buf_create_user_command(0, "Jump", function(opts)
    local parser = yaml_parser()
    if not parser then return end
    local wanted = opts.args
    for _, item in ipairs(yaml_items(parser)) do
        if item.label == wanted then
            vim.api.nvim_win_set_cursor(0, { item.lnum, 0 })
            vim.cmd("normal! zz")
            return
        end
    end
    vim.notify("No YAML path: " .. wanted, vim.log.levels.WARN)
end, {
    nargs = "+",
    desc = "Jump to YAML path",
    complete = function(arg_lead)
        local parser = yaml_parser(true)
        if not parser then return {} end
        local items = yaml_items(parser)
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
    { buffer = true, desc = "Jump to YAML path" })

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃ Yank the path (<localleader>yp)                                           ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
vim.keymap.set("n", "<localleader>yp", function()
    if not yaml_parser() then return end
    local path = yaml_path(vim.treesitter.get_node())
    vim.fn.setreg("+", path)
    vim.notify("Copied: " .. path)
end, { buffer = true, desc = "Copy YAML path" })

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃ Yank the value (<localleader>yv)                                          ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
-- the value of the pair (or sequence item) that the path points at
vim.keymap.set("n", "<localleader>yv", function()
    if not yaml_parser() then return end
    local node = vim.treesitter.get_node()
    while node do
        local is_pair = node:type() == "block_mapping_pair"
        local is_sequence_item = node:type() == "block_sequence_item"
        if is_pair then
            node = node:field("value")[1]
            break
        elseif is_sequence_item then
            node = node:named_child(0)
            break
        end
        node = node:parent()
    end
    if not node then
        vim.notify("No value at cursor", vim.log.levels.WARN)
        return
    end
    local text = vim.treesitter.get_node_text(node, 0)
    vim.fn.setreg("+", text)
    vim.notify("Copied: " .. text:gsub("%s+", " "):sub(1, 60))
end, { buffer = true, desc = "Copy YAML value" })
