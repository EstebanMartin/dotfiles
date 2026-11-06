vim.schedule(function()
  vim.pack.add({
    { src = "https://github.com/ibhagwan/fzf-lua" },
  })

  ---@module "fzf-lua"
  ---@type fzf-lua.Config|{}
  ---@diagnostic disable: missing-fields
  require("fzf-lua").setup({})
  require("fzf-lua").register_ui_select()
end)

-- =================================================================
-- gO: Fuzzy find document symbols
-- =================================================================
vim.keymap.set("n", "gO",
  function() require("fzf-lua").lsp_document_symbols() end,
  { desc = "[F]uzzy [S]ymbols" }
)

-- =================================================================
-- grr: Fuzzy find references
-- =================================================================
vim.keymap.set("n", "grr",
  function() require("fzf-lua").lsp_references() end,
  { desc = "[F]uzzy [R]eferences" }
)

-- =================================================================
-- <C-x><C-f>: Fuzzy complete path
-- =================================================================
vim.keymap.set({ "n", "x", "i" }, "<C-x><C-f>",
  function()
    require("fzf-lua").complete_path({ cmd = "find ." })
  end,
  { silent = true, desc = "Fuzzy complete path" }
)

-- =================================================================
-- <leader>fb: Fuzzy find buffers
-- =================================================================
vim.keymap.set("n", "<leader>fb",
  function() require("fzf-lua").buffers() end,
  { desc = "[F]uzzy [D]ap Commands" }
)

-- =================================================================
-- <leader>fd: Fuzzy find dap commands
-- =================================================================
vim.keymap.set("n", "<leader>fd",
  function() require("fzf-lua").dap_commands() end,
  { desc = "[F]uzzy [D]ap Commands" }
)

-- =================================================================
-- <leader>ff: Fuzzy find files
-- =================================================================
vim.keymap.set("n", "<leader>ff",
  function() require("fzf-lua").files() end,
  { desc = "[F]uzzy [F]iles" }
)

-- =================================================================
-- <leader>fg: Fuzzy find text (grep)
-- =================================================================
vim.keymap.set("n", "<leader>fg",
  function() require("fzf-lua").live_grep_native() end,
  { desc = "[F]uzzy [G]rep" }
)

-- =================================================================
-- <leader>fr: Resume last fuzzy search
-- =================================================================
vim.keymap.set("n", "<leader>fr",
  function() require("fzf-lua").resume() end,
  { desc = "[F]uzzy [R]esume" }
)

-- =================================================================
-- <leader>ft: Fuzzy find filetypes
-- =================================================================
vim.keymap.set("n", "<leader>ft",
  function() require("fzf-lua").filetypes() end,
  { desc = "[F]uzzy file[T]ypes" }
)
