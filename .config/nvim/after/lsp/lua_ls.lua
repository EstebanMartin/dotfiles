-- Workspace setup (LuaJIT runtime) lives in
-- the project's .luarc.json, which lua_ls reads on its own; this config's is
-- at the root of ~/.config/nvim.
---@type vim.lsp.Config
return {
    ---@type lspconfig.settings.lua_ls
    settings = {
        Lua = {
            workspace = {
                library = vim.list_extend({
                    vim.env.VIMRUNTIME .. "/lua",
                    vim.env.VIMRUNTIME .. "/lua/vim/_meta",
                    "${3rd}/luv/library",
                    -- Only each plugin's lua/ dir (skips tests, docs, deps).
                }, vim.fn.glob(vim.fn.stdpath("data") .. "/site/pack/*/opt/*/lua", false, true)),
                maxPreload = 2000,
                preloadFileSize = 200,
            },
            codeLens = {
                enable = true,
            },
            hint = {
                enable = true,
                setType = true,
                paramName = "All",
                paramType = true,
                semicolon = "All",
                arrayIndex = "All",
                await = true,
            },
        },
    },
}
