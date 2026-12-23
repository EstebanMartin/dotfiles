-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃ Plugin and setup (deferred, except when starting in a directory)          ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
local function load_oil()
    vim.pack.add({ "https://github.com/stevearc/oil.nvim" })
    -- the default default_file_explorer also disables netrw, so only oil
    -- handles `:edit some/dir`
    require("oil").setup({
        watch_for_changes = true, -- reload on changes outside Neovim
        skip_confirm_for_simple_edits = true, -- no popup unless deleting
        view_options = {
            show_hidden = true, -- show dotfiles; g. toggles
        },
        lsp_file_methods = {
            autosave_changes = "unmodified", -- save what an LSP rename touched
        },
        keymaps = { -- added to the defaults; g? lists them all
            -- share files with Finder or another Neovim
            ["gy"] = "actions.copy_to_system_clipboard",
            ["gp"] = "actions.paste_from_system_clipboard",
        },
        win_options = {
            -- directory shown in the winbar, cut from the left when too long
            winbar = "%<%{fnamemodify("
                .. "v:lua.require('oil').get_current_dir(), ':~')}",
        },
    })
end

-- `nvim .` needs oil ready when the directory opens; files can wait
local first_arg = vim.fn.argv(0) --[[@as string]] -- argv(n) is one name
local starts_in_a_directory = vim.fn.isdirectory(first_arg) == 1
if starts_in_a_directory then load_oil() else vim.schedule(load_oil) end

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃ Keymaps                                                                   ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
-- open the parent directory of the current file from any buffer; inside an
-- oil buffer `-` already goes up one level
vim.keymap.set("n", "-", "<Cmd>Oil<CR>", { desc = "Parent directory" })
