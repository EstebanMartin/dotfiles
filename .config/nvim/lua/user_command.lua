-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃ :CopyPath                                                                 ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
vim.api.nvim_create_user_command("CopyPath", function(opts)
    -- `:CopyPath` -> lib/foo.go, `:10,15CopyPath` -> lib/foo.go:10-15
    local file = vim.api.nvim_buf_get_name(0)
    local is_unnamed_buffer = file == ""
    if is_unnamed_buffer then
        vim.notify("Buffer has no file", vim.log.levels.WARN)
        return
    end

    -- relative to the repo: same on every machine, no home dir leaked
    local repo_root = vim.fs.root(0, ".git")
    local path = repo_root and vim.fs.relpath(repo_root, file) or file

    local has_range = opts.range > 0
    local spans_many_lines = opts.line2 ~= opts.line1
    if has_range then
        path = path .. ":" .. opts.line1
        -- "-" rather than ":", which would read as a column
        if spans_many_lines then path = path .. "-" .. opts.line2 end
    end

    vim.fn.setreg("+", path) -- the system clipboard
    vim.notify("Copied: " .. path) -- a silent copy looks like a failed one
end, { range = true, desc = "Copy git-relative path, with optional lines" })

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃ :GitURL [branch]                                                          ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
local function git(...)
    local file_dir = vim.fn.expand("%:p:h") -- the file's repo, not the cwd's
    local lines = vim.fn.systemlist({ "git", "-C", file_dir, ... })
    local worked = vim.v.shell_error == 0
    return worked and lines or {} -- {} so callers can use [1]
end

-- GitHub #L1-L2, GitLab #L1-2, Bitbucket #lines-1:2 (only GitHub tested)
local function anchor(web_url, first, last)
    local is_bitbucket = web_url:find("bitbucket.org", 1, true)
    local is_gitlab = web_url:find("gitlab.com", 1, true)
    if is_bitbucket then return ("#lines-%d:%d"):format(first, last) end
    if first == last then return "#L" .. first end
    local range_format = is_gitlab and "#L%d-%d" or "#L%d-L%d"
    return range_format:format(first, last)
end

vim.api.nvim_create_user_command("GitURL", function(opts)
    -- Copies the web URL of the file or range: a permalink to HEAD when it
    -- is pushed, else the default branch; a branch argument forces that branch
    local file = vim.api.nvim_buf_get_name(0)
    local repo_root = vim.fs.root(0, ".git")
    -- in a fork, origin is yours; upstream is what others open
    local remote_url = git("remote", "get-url", "upstream")[1]
        or git("remote", "get-url", "origin")[1]
    local is_unnamed_buffer = file == ""
    if is_unnamed_buffer or not repo_root or not remote_url then
        vim.notify("Need a file in a git repo with a remote",
            vim.log.levels.WARN)
        return
    end

    local ref = opts.args
    local wants_branch = ref ~= ""
    local is_pushed = #git("branch", "-r", "--contains", "HEAD") > 0
    -- a commit never moves, a branch does; but an unpushed commit is a 404
    local wants_permalink = is_pushed and not wants_branch
    if wants_permalink then
        ref = git("rev-parse", "HEAD")[1] or "HEAD"
    elseif not wants_branch then
        -- the remote's default branch, not an assumed "main"
        local origin_head = git("rev-parse", "--abbrev-ref", "origin/HEAD")[1]
        ref = (origin_head or "origin/main"):gsub("^origin/", "")
    end

    -- git@host:org/repo.git isn't browsable, https is
    local web_url = remote_url:gsub("^git@([^:]+):", "https://%1/")
    web_url = web_url:gsub("%.git$", "")
    local is_gitlab = web_url:find("gitlab.com", 1, true)
    local blob_path = is_gitlab and "/-/blob/" or "/blob/"

    local has_range = opts.range > 0
    local line_anchor = has_range and anchor(web_url, opts.line1, opts.line2)
        or ""
    local path_in_repo = vim.fs.relpath(repo_root, file)
    local link = web_url .. blob_path .. ref .. "/" .. path_in_repo
        .. line_anchor

    vim.fn.setreg("+", link)
    vim.notify("Copied: " .. link)
end, {
    desc = "Copy remote URL (permalink when pushed)",
    nargs = "?",
    range = true,
    -- local branch names
    complete = function(typed)
        local branches = git(
            "for-each-ref", "--format=%(refname:short)", "refs/heads/"
        )
        return vim.tbl_filter(function(branch)
            return vim.startswith(branch, typed)
        end, branches)
    end,
})
