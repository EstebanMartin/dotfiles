-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃ Plugin (deferred: vim.schedule)                                           ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
-- it only provides :TS* and the installer, so it can wait for startup
-- parsers install on first use (needs the tree-sitter CLI and a C compiler)
vim.schedule(function()
    vim.pack.add({ "https://github.com/nvim-treesitter/nvim-treesitter" })
end)

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃ Update                                                                    ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
-- the vim.pack equivalent of lazy.nvim's build = ":TSUpdate": parsers must
-- match the plugin version, so update them whenever the plugin updates
vim.api.nvim_create_autocmd("PackChanged", {
    desc = "Update treesitter parsers with the plugin",
    callback = function(ev)
        local data = ev.data
        local is_treesitter = data.spec.name == "nvim-treesitter"
        local was_updated = data.kind == "update"
        if not (is_treesitter and was_updated) then return end

        local is_loaded = data.active
        if not is_loaded then vim.cmd.packadd("nvim-treesitter") end
        vim.cmd("TSUpdate")
    end,
})

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃ Highlighting, installing the parser on demand                             ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
local tried = {} -- languages already attempted this session, so no retry loop
vim.api.nvim_create_autocmd("FileType", {
    desc = "Start treesitter, installing the parser first if needed",
    callback = function(args)
        -- needs only the installed parsers (stdpath("data")/site), not the
        -- plugin, so it works before the plugin is added
        local has_parser = pcall(vim.treesitter.start, args.buf)
        if has_parser then return end

        local lang = vim.treesitter.language.get_lang(args.match)
        if not lang or tried[lang] then return end -- unknown, or already tried
        tried[lang] = true
        -- scheduled: the plugin itself is added by the scheduled call above
        vim.schedule(function()
            local ts = require("nvim-treesitter")
            local is_available = vim.list_contains(ts.get_available(), lang)
            if not is_available then return end
            ts.install(lang):await(function()
                vim.schedule(function()
                    local is_still_open = vim.api.nvim_buf_is_valid(args.buf)
                    if is_still_open then
                        pcall(vim.treesitter.start, args.buf)
                    end
                end)
            end)
        end)
    end,
})
