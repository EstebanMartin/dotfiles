-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃ Plugin and setup (deferred: InsertEnter)                                  ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
-- only needed once you type: add and set it up on the first insert
vim.api.nvim_create_autocmd("InsertEnter", {
    once = true,
    desc = "Add and set up nvim-autopairs on the first insert",
    callback = function()
        vim.pack.add({ "https://github.com/windwp/nvim-autopairs" })
        require("nvim-autopairs").setup({
            check_ts = true, -- treesitter: no pairs inside strings or comments
        })
    end,
})
