vim.pack.add({
    { src = "https://github.com/rose-pine/neovim", name = "rose-pine" },
})
require("rose-pine").setup({
    styles = { italic = false },
    -- Moon's blue: the default keyword color is too dim on the dark background
    palette = { main = { pine = "#3e8fb0" } },
    highlight_groups = {
        Boolean = { bold = true },
        Conditional = { bold = true },
        Constant = { bold = true },
        Function = { bold = true },
        Keyword = { bold = true },
        Operator = { bold = true },
        PreCondit = { bold = true },
        Type = { bold = true },
        TypeDef = { bold = true },
        -- if/for/return/import: Treesitter groups that don't inherit Keyword
        ["@keyword.conditional"] = { bold = true },
        ["@keyword.repeat"] = { bold = true },
        ["@keyword.return"] = { bold = true },
        ["@keyword.import"] = { bold = true },
        ["@keyword.exception"] = { bold = true },
    }
})
vim.cmd("colorscheme rose-pine")
