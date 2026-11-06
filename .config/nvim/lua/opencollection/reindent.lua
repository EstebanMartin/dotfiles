-- Re-indent the YAML block scalar (`data: |`) around the cursor after pasting JSON into it.
-- Line based, not treesitter: a bad paste (lines at column 0) breaks the YAML parse.
local M = {}

local HEADER = "^(%s*)[%w_%-]+:%s*[|>][+-]?%d*%s*$"

---Re-indent the block scalar body to header indent + shiftwidth, keeping relative indentation.
---@param buf integer?
function M.run(buf)
    buf = buf or vim.api.nvim_get_current_buf()
    local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
    local cur = vim.api.nvim_win_get_cursor(0)[1]

    -- header: nearest block-scalar header at or above the cursor
    local hdr, hdr_indent
    for i = cur, 1, -1 do
        local ind = lines[i]:match(HEADER)
        if ind then hdr, hdr_indent = i, #ind break end
    end
    if not hdr then
        vim.notify("No block scalar (`key: |`) at or above the cursor", vim.log.levels.WARN)
        return
    end

    -- body: until the next yaml key / list item at or below the header's indent
    local last = hdr
    for i = hdr + 1, #lines do
        local ind, rest = lines[i]:match("^(%s*)(.*)$")
        if rest ~= "" and #ind <= hdr_indent and (rest:match("^[%w_%-]+:%s") or rest:match("^[%w_%-]+:$") or rest:match("^%-%s")) then
            break
        end
        last = i
    end
    while last > hdr and lines[last]:match("^%s*$") do last = last - 1 end -- keep trailing blanks out
    if last == hdr then return end

    local min
    for i = hdr + 1, last do
        if lines[i]:match("%S") then
            local n = #lines[i]:match("^%s*")
            min = min and math.min(min, n) or n
        end
    end
    min = min or 0

    local pad = (" "):rep(hdr_indent + vim.fn.shiftwidth())
    local out = {}
    for i = hdr + 1, last do
        out[#out + 1] = lines[i]:match("%S") and (pad .. lines[i]:sub(min + 1)) or ""
    end
    vim.api.nvim_buf_set_lines(buf, hdr, last, false, out)
end

return M
