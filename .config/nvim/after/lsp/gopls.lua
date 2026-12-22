-- Merged over nvim-lspconfig's gopls config.
---@type vim.lsp.Config
return {
    settings = {
        gopls = {
            staticcheck = true,     -- extra analyzers, off by default
            gofumpt = true,         -- stricter formatting than gofmt
            usePlaceholders = true, -- parameter placeholders on completion
            analyses = {
                unusedparams = true,
                nilness = true,
                unusedvariable = true,
            },
            -- inlay hints (all off by default)
            hints = {
                assignVariableTypes = true,
                compositeLiteralFields = true,
                constantValues = true,
                functionTypeParameters = true,
                parameterNames = true,
                rangeVariableTypes = true,
            },
            -- shown by vim.lsp.codelens, run with `grx`
            codelenses = {
                gc_details = true,
                generate = true,
                test = true,
                tidy = true,
                upgrade_dependency = true,
                vendor = true,
            },
        },
    },
}
