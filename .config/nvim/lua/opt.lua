-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃ Leaders                                                                   ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
vim.g.mapleader = " "      -- easiest key to hit: <leader> maps stay cheap
vim.g.maplocalleader = ";" -- own prefix for filetype maps, no clash

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃ Line numbers and gutter                                                   ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
vim.opt.number = true         -- absolute number: always know where you are
vim.opt.relativenumber = true -- distances make "5j" / "3dd" a glance
vim.opt.signcolumn = "yes"    -- reserved, so signs never shift the text
vim.opt.cursorline = true     -- quickest way to find the cursor

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃ Windows and layout                                                        ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
vim.opt.splitbelow = true    -- horizontal splits open below, reading order
vim.opt.splitright = true    -- vertical splits open to the right, same
vim.opt.splitkeep = "screen" -- opening a split never makes other text jump
vim.opt.laststatus = 3       -- one global status line, more room for code
vim.opt.scrolloff = 8        -- context lines around the cursor, never the edge
vim.opt.wrap = false         -- long lines stay one line, structure stays clear
vim.api.nvim_create_autocmd("FileType", {
    pattern = { "markdown", "text" },
    desc = "Wrap prose, so it needs no horizontal scroll",
    callback = function()
        vim.opt_local.wrap = true
        vim.opt_local.linebreak = true   -- break between words, not inside them
        vim.opt_local.breakindent = true -- wrapped lines keep the indent
    end,
})

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃ Look                                                                      ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
vim.opt.winborder = "rounded" -- floats get visible edges, don't blend in
vim.opt.pumborder = "rounded" -- same for the completion menu
vim.opt.fillchars = {
    eob = " ",          -- hide ~ after the last line, less noise
    vert = "┃",         -- thick window separators, easy to see where one ends
    horiz = "━",
    horizup = "┻",
    horizdown = "┳",
    vertleft = "┫",
    vertright = "┣",
    verthoriz = "╋",
}
vim.opt.title = true          -- terminal/tmux title = file name

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃ Indentation                                                               ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
vim.opt.expandtab = true -- Tab inserts spaces: same look everywhere
vim.opt.tabstop = 4      -- one width for indents, others follow it
vim.opt.shiftwidth = 0   -- 0 = tabstop, so ">>" matches what Tab inserts
vim.opt.softtabstop = -1 -- -1 = shiftwidth, <BS> removes a whole indent

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃ Search                                                                    ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
vim.opt.ignorecase = true -- lowercase finds any case, no thinking needed
vim.opt.smartcase = true  -- a capital makes it exact: cheap narrowing

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃ Files and safety                                                          ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
vim.opt.clipboard = "unnamedplus" -- yank/paste use the system clipboard
vim.opt.undofile = true           -- undo history survives closing the file
vim.opt.swapfile = false          -- no .swp clutter; undofile is enough
vim.opt.modelines = 0             -- files can't set options via comments
vim.opt.confirm = true            -- :q with unsaved changes asks, not errors

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃ Input timing                                                              ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
vim.opt.timeoutlen = 700 -- time to finish a key combo, e.g. <C-w>d<C-w>d
vim.opt.updatetime = 250 -- CursorHold fires sooner: faster hover/diag floats

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃ Editing                                                                   ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
vim.opt.virtualedit = "block" -- visual-block can select past short lines
-- ftplugins often re-enable these flags, so reset them on every FileType
vim.api.nvim_create_autocmd("FileType", {
    desc = "Disable automatic comment continuation",
    callback = function()
        vim.opt_local.formatoptions:remove("o") -- no comment leader on o / O
        vim.opt_local.formatoptions:remove("r") -- no comment leader on <CR>
    end,
})

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃ Diagnostics                                                               ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
vim.diagnostic.config({
    severity_sort = true,   -- errors show above warnings on the same line
    virtual_text = {        -- message beside the code, so you don't need <C-w>d
        current_line = true, -- only at the cursor; signs mark the other lines
        source = "if_many", -- name the server only when there are several
    },
    jump = {                -- after ]d / [d, show the full message in a float
        on_jump = function()
            vim.diagnostic.open_float({ scope = "cursor", focus = false })
        end,
    },
})

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃ Folding (treesitter)                                                      ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
vim.opt.foldmethod = "expr"
vim.opt.foldexpr = "v:lua.vim.treesitter.foldexpr()"
vim.opt.foldlevel = 99 -- start with folds open
vim.opt.foldtext = "" -- a folded line keeps its syntax colors

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃ Completion (LSP completion is enabled in autocmd.lua)                     ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
vim.opt.complete = {
    ".", -- this buffer
    "w", -- other windows
    "b", -- listed buffers
}
vim.opt.completeopt = {
    "menuone", -- menu even for a single item
    "noselect", -- nothing preselected, Enter never inserts
    "fuzzy", -- fuzzy matching and ranking
}
vim.opt.pumheight = 10 -- long lists can't cover half the screen

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃ Cmdline autocompletion                                                    ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
vim.opt.wildmode = {
    "noselect:lastused", -- nothing preselected: Enter runs what you typed
    "full",              -- complete the full match, cycle with <Tab>
}
-- <Tab> inside a mapping is not wildchar, <C-z> is: `;j` -> `:Jump <C-z>`
vim.opt.wildcharm = vim.fn.char2nr(vim.keycode("<C-z>"))
vim.opt.wildoptions = {
    "pum",   -- matches in a popup menu, easier to read
    "fuzzy", -- :set ft=mkdn<Tab> can find markdown; typos and gaps are fine
}

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃ Find files (:find, fuzzy, ripgrep)                                        ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
local files = {}
function _G.find_files(cmdarg)
    -- read once per cmdline: typing in :find doesn't rerun rg, but new files
    -- always show up
    if not files.list then
        -- rg skips what .gitignore lists
        files.list = vim.fn.systemlist({ "rg", "--files", "--hidden",
            "--glob", "!.git" })
    end
    if cmdarg == "" then return files.list end
    return vim.fn.matchfuzzy(files.list, cmdarg)
end
vim.api.nvim_create_autocmd("CmdlineEnter", {
    pattern = ":",
    desc = "Forget the :find file list, so the next one is fresh",
    callback = function() files.list = nil end,
})
vim.opt.findfunc = "v:lua.find_files"

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃ Grep (ripgrep)                                                            ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
-- quickfix needs ~0.1 ms a match (43k matches = 5 s): keep only the first N
vim.g.grep_limit = 5000
-- the explicit "." stops rg from waiting on stdin
-- \| because :grep reads a bare | as a command separator
vim.opt.grepprg = "rg --vimgrep --smart-case $* . \\| head -n "
    .. vim.g.grep_limit
vim.opt.grepformat = { "%f:%l:%c:%m" } -- rg's file:line:col:text

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃ LSP features                                                              ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
-- gopls only sends the hints enabled in after/lsp/gopls.lua
vim.lsp.inlay_hint.enable(true)

-- run a lens (e.g. gopls "run test") with the default `grx` mapping
vim.lsp.codelens.enable(true)

-- renaming one tag of a pair renames its partner (HTML/JSX servers)
vim.lsp.linked_editing_range.enable(true)

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃ Messages (ui2, experimental)                                              ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
-- errors go to a pager you can reopen with `g<` or :messages
require("vim._core.ui2").enable({
    msg = {
        targets = {
            default = "msg",     -- notifications: floating popup, fades out
            emsg = "pager",      -- :echoerr / E123-style errors
            echoerr = "pager",
            lua_error = "pager", -- Lua errors, e.g. from the config
            rpc_error = "pager", -- errors from LSP and other plugins
        },
    },
})

vim.opt.messagesopt = {
    "hit-enter",    -- required (or "wait:n"); ui2 doesn't prompt
    "history:500",  -- remembered for :messages and g<
    "timeout:5000", -- popup stays visible for 5 seconds
    "progress:c",   -- progress messages (e.g. LSP) in the cmdline
}
