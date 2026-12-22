-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃ Plugin and setup (deferred: vim.schedule)                                 ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
-- only needed when you edit: wait until startup is done
vim.schedule(function()
    vim.pack.add({ "https://github.com/Wansmer/treesj" })
    require("treesj").setup({ use_default_keymaps = false }) -- keys below
end)

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃ Keymaps: gs split or join, gS the same recursively                        ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
vim.keymap.set("n", "gs", function()
    require("treesj").toggle()
end, { desc = "Split or join the code block" })

-- recursive: also splits or joins every block nested inside
vim.keymap.set("n", "gS", function()
    require("treesj").toggle({ split = { recursive = true } })
end, { desc = "Split or join the code block, recursively" })
