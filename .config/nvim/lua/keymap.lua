-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃ <C-y> (insert): accept the first completion item if none is selected      ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
vim.keymap.set("i", "<C-y>", function()
    local is_menu_open = vim.fn.pumvisible() == 1
    local has_selection = vim.fn.complete_info({ "selected" }).selected ~= -1
    if is_menu_open and not has_selection then
        -- "noselect" opens the menu with nothing selected: a plain <C-y>
        -- would do nothing
        return "<C-n><C-y>"
    end
    return "<C-y>"
end, {
    expr = true,
    replace_keycodes = true,
    desc = "Accept completion (first item if none selected)",
})

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃ Toggles: <leader>t + the first letter of what it toggles                  ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
vim.keymap.set("n", "<leader>ti", function()
    vim.lsp.inlay_hint.enable(not vim.lsp.inlay_hint.is_enabled())
end, { desc = "[T]oggle [I]nlay hints" })

vim.keymap.set("n", "<leader>tr", "<Cmd>set relativenumber!<CR>", {
    desc = "[T]oggle [R]elative numbers",
})

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃ Finders: <leader>f + the first letter, each starts the native command     ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
-- the cmdline autocompletes as you type (see opt.lua), so no picker is needed
local finders = {
    { "ff", ":find ",        "[F]ind [F]iles" },
    { "fg", ":silent grep ", "[F]ind by [G]rep" },
    { "fb", ":buffer ",      "[F]ind [B]uffers" },
    { "ft", ":setfiletype ", "[F]ind file[T]ypes" },
    { "fd", ":Dap",          "[F]ind [D]ap commands" },
}
for _, finder in ipairs(finders) do
    local key, command, desc = unpack(finder)
    vim.keymap.set("n", "<leader>" .. key, command, { desc = desc })
end

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃ Cmdline: insert a path while typing a command                             ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
-- e.g. `:cd <C-g>r`, `:e <C-g>h/other.go`; works after any command
vim.keymap.set("c", "<C-g>r", function()
    local git_root = vim.fs.root(0, ".git")
    local is_in_a_repo = git_root ~= nil
    if not is_in_a_repo then
        vim.notify("No git root for this buffer", vim.log.levels.WARN)
    end
    return git_root or ""
end, { expr = true, desc = "Insert git root" })

vim.keymap.set("c", "<C-g>h", "<C-r>=expand('%:p:h')<CR>", {
    desc = "Insert current file's directory",
})

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃ Diagnostics: yd copy the message                                          ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
-- every message on the cursor line, one per line: paste it into a search or
-- a ticket without selecting it in the popup
vim.keymap.set("n", "yd", function()
    local diagnostics = vim.diagnostic.get(0, { lnum = vim.fn.line(".") - 1 })
    if #diagnostics == 0 then
        vim.notify("No diagnostic on this line", vim.log.levels.WARN)
        return
    end
    local text = table.concat(vim.tbl_map(function(diagnostic)
        return diagnostic.message
    end, diagnostics), "\n")
    vim.fn.setreg("+", text)
    vim.notify("Copied: " .. text)
end, { desc = "[Y]ank [D]iagnostic message" })

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃ Surround: select text, then S + the opening character                     ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
-- change the selection, then paste it back between the typed pair
local wrappers = {
    ['"'] = '"',
    ["'"] = "'",
    ["("] = ")",
    ["["] = "]",
    ["{"] = "}",
}
for open, close in pairs(wrappers) do
    local keys = "c" .. open .. '<C-r>"' .. close .. "<Esc>"
    vim.keymap.set("x", "S" .. open, keys, {
        desc = "Wrap selection in " .. open .. close,
    })
end

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃ Terminal: <Esc><Esc> back to normal mode                                  ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
vim.keymap.set("t", "<Esc><Esc>", "<C-\\><C-n>", {
    desc = "Terminal normal mode",
})

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃ Terminal buffers: gF and copy on select                                   ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
-- terminals have no filetype, so no ftplugin: set the keys on each TermOpen
vim.api.nvim_create_autocmd("TermOpen", {
    desc = "Terminal keys: gF jump and copy on select",
    callback = function(ev)
        vim.keymap.set("n", "gF", function()
            local word = vim.fn.expand("<cWORD>")
            local file, line = word:match("^(.-):(%d+)")
            local has_location = file ~= nil
            if not has_location then
                return vim.notify("No path:line here", vim.log.levels.WARN)
            end
            -- like quickfix: the output stays visible, the file opens in
            -- the window the terminal was opened from
            vim.cmd.wincmd("p")
            vim.cmd(("edit +%s %s"):format(line, vim.fn.fnameescape(file)))
        end, { buffer = ev.buf, desc = "Open path:line in previous window" })

        -- no extra `y` after selecting with the mouse
        vim.keymap.set("v", "<LeftRelease>", "y", {
            buffer = ev.buf,
            desc = "Copy on select",
        })
    end,
})
