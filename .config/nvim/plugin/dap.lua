-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃ Plugins and setup (deferred: vim.schedule)                                ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
-- debugging is only needed once a session starts: wait until startup is done
vim.schedule(function()
    vim.pack.add({
        "https://github.com/mfussenegger/nvim-dap",
        "https://github.com/leoluz/nvim-dap-go", -- the delve adapter
        "https://github.com/igorlfs/nvim-dap-view", -- scopes, watches, ...
        "https://github.com/theHamsta/nvim-dap-virtual-text", -- values inline
    })

    require("dap-go").setup()
    -- auto_toggle opens and closes the panels together with the session
    require("dap-view").setup({ auto_toggle = true })
    require("nvim-dap-virtual-text").setup({
        display_callback = function(variable)
            local name = variable.name:lower()
            local value = variable.value:lower()
            local looks_like_a_secret = name:match("secret")
                or name:match("api")
                or value:match("secret")
                or value:match("api")
            -- never show anything that looks like a secret next to the code
            if looks_like_a_secret then return " ***** " end

            local is_too_long = #variable.value > 15
            if is_too_long then
                return " " .. variable.value:sub(1, 15) .. "... "
            end
            return " " .. variable.value
        end,
    })

    -- the picker lists dap-go's config names: say what each one builds
    local renamed = {
        ["Debug test"] = "Debug test: current file only",
        ["Debug test (go.mod)"] = "Debug test: whole package",
    }
    for _, config in ipairs(require("dap").configurations.go) do
        config.name = renamed[config.name] or config.name
    end

    -- on a breakpoint, reuse a window already showing the file
    require("dap").defaults.fallback.switchbuf = "usevisible,usetab,uselast"
end)

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃ Layout                                                                    ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
vim.api.nvim_create_autocmd("FileType", {
    pattern = "dap-view",
    desc = "Let <C-w>= and <C-w>_ resize the dap-view panel",
    callback = function() vim.wo[0][0].winfixheight = false end,
})

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃ Keymaps: <leader>d + the first letter of the action                       ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
-- { key, nvim-dap function, description }
local actions = {
    { "<leader>dc", "continue", "[D]ebug [C]ontinue" },
    { "<leader>db", "toggle_breakpoint", "[D]ebug [B]reakpoint toggle" },
    { "<leader>di", "step_into", "[D]ebug Step [I]nto" },
    { "<leader>du", "step_out", "[D]ebug Step O[U]t" },
    { "<leader>dn", "step_over", "[D]ebug Step [N]ext" },
    { "<leader>dt", "terminate", "[D]ebug [T]erminate" },
}
for _, action in ipairs(actions) do
    local key, name, desc = unpack(action)
    vim.keymap.set("n", key, function()
        require("dap")[name]()
    end, { desc = desc })
end
