-- main │ server/handler.go ●        ⌕ 3/12 │ 2 unsaved │ E:1 W:3 │ 12:5
-- a %( %) group hides itself, separator included, when its value is empty
vim.opt.shortmess:append("S") -- hide the built-in [3/12], shown here instead
function _G.stl_search()
    if vim.v.hlsearch == 0 then return "" end
    local ok, s = pcall(vim.fn.searchcount, { maxcount = 999, timeout = 50 })
    if not ok or (s.total or 0) == 0 then return "" end
    return ("⌕ %d/%s"):format(s.current, s.total > 999 and ">999" or s.total)
end

function _G.stl_unsaved() -- in other files
    local count = #vim.fn.getbufinfo({ buflisted = 1, bufmodified = 1 })
    if vim.bo.modified and vim.bo.buflisted then count = count - 1 end
    return count > 0 and count .. " unsaved" or ""
end

vim.opt.statusline = " %(%$DiagnosticHint$%{get(b:, 'git_branch', '')}%* │ %)"
    .. "%<%f%( %h%r%)%( %$DiagnosticWarn$%{&modified ? '●' : ''}%*%)%="
    .. "%(%$DiagnosticInfo$%{v:lua.stl_search()}%* │ %)"
    .. "%(%$DiagnosticWarn$%{v:lua.stl_unsaved()}%* │ %)"
    .. "%(%{%v:lua.vim.diagnostic.status()%} │ %)%l:%c "

vim.api.nvim_create_autocmd({ "BufEnter", "FocusGained" }, {
    desc = "Look up the git branch, in the background",
    callback = function(ev)
        local dir = vim.fs.root(ev.buf, ".git") or vim.fn.getcwd()
        vim.system({ "git", "-C", dir, "branch", "--show-current" }, {},
            vim.schedule_wrap(function(result)
                if not vim.api.nvim_buf_is_valid(ev.buf) then return end
                vim.b[ev.buf].git_branch = vim.trim(result.stdout)
                vim.cmd.redrawstatus()
            end))
    end,
})
