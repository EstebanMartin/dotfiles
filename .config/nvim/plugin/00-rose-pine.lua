vim.pack.add({
    { src = "https://github.com/rose-pine/neovim", name = "rose-pine" },
})
require("rose-pine").setup({
    styles = { italic = false },
    -- Colors with too little contrast against the background (goal: 4.5:1)
    palette = {
        main = { pine = "#3e8fb0" }, -- keywords; Moon's blue
        dawn = {
            gold = "#995f10", -- strings
            rose = "#3567cc", -- functions, booleans; blue, since red is for errors
            foam = "#1e7962", -- types, fields; greener, to stay distinct from keywords
            iris = "#7a6197", -- parameters
            subtle = "#6c6885", -- comments, operators
        },
    },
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
