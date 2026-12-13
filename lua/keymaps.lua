local keymap = vim.keymap.set
local s = { silent = true }

vim.g.mapleader = " "

-- keymap("n", "<space>", "<Nop>")

keymap("i", "jk", "<ESC>")

-- splits
keymap("n", "<leader>-", ":split<CR>")
keymap("n", "<leader>|", ":vsplit<CR>")

-- buffer navigation
keymap("n", "<S-h>", ":bprev<CR>", s)
keymap("n", "<S-l>", ":bnext<CR>", s)

-- quickfix navigation
keymap("n", "<A-k>", ":cprev<CR>", s)
keymap("n", "<A-j>", ":cnext<CR>", s)

-- Switch window
keymap("n", "<C-h>", "<C-W>h")
keymap("n", "<C-j>", "<C-W>j")
keymap("n", "<C-k>", "<C-W>k")
keymap("n", "<C-l>", "<C-W>l")

-- window resizing
keymap("n", "<C-Up>", ":resize +2<CR>", { desc = "Increase window height" })
keymap("n", "<C-Down>", ":resize -2<CR>", { desc = "Decrease window height" })
keymap("n", "<C-Left>", ":vertical resize -2<CR>", { desc = "Decrease window width" })
keymap("n", "<C-Right>", ":vertical resize +2<CR>", { desc = "Increase window width" })


-- keymap("n", "j", function()
--     return tonumber(vim.api.nvim_get_vvar("count")) > 0 and "j" or "gj"
-- end, { expr = true, silent = true }) -- Move down, but use 'gj' if no count is given
-- keymap("n", "k", function()
--     return tonumber(vim.api.nvim_get_vvar("count")) > 0 and "k" or "gk"
-- end, { expr = true, silent = true }) -- Move up, but use 'gk' if no count is given
keymap("n", "<C-d>", "<C-d>zz")                 -- Scroll down and center the cursor
keymap("n", "<C-u>", "<C-u>zz")                 -- Scroll up and center the cursor
-- shortcut
keymap("n", "<leader>w", "<cmd>w!<CR>", s)      -- Save the current file
keymap("n", "<leader>q", "<cmd>q<CR>", s)       -- Quit Neovim
keymap("n", "<leader>te", "<cmd>tabnew<CR>", s) -- Open a new tab
keymap("n", "<leader>|", "<cmd>vsplit<CR>", s)  -- Split the window vertically
keymap("n", "<leader>-", "<cmd>split<CR>", s)   -- Split the window horizontally
keymap("n", "<leader>li", ":LspInfo<CR>", s)
-- clipboard
-- Yank the visual selection as a fenced Markdown code block (language inferred
-- from the filetype) into the system clipboard.
local codeblock = require("utils.codeblock")
keymap("x", "<leader>y", codeblock.yank, { desc = "Yank selection as Markdown code block" })

keymap("t", "<Esc>", "<C-\\><C-N>") -- Exit terminal mode

-- Change directory to the current file's directory
-- keymap("n", "<leader>cd", '<cmd>lua vim.fn.chdir(vim.fn.expand("%:p:h"))<CR>')

local opts = { noremap = true, silent = true }
-- lsp
keymap("n", "gd", "<cmd>lua vim.lsp.buf.definition()<CR>", opts)  -- Go to definition
keymap("n", "gD", "<cmd>lua vim.lsp.buf.declaration()<CR>", opts) -- Go to declaration

keymap("n", "grf", ":lua vim.lsp.buf.format()<CR>", s)            -- Format the current buffer using LSP
keymap("n", "<leader>lf", ":lua vim.lsp.buf.format()<CR>", s)     -- Format the current buffer using LSP
keymap("n", "<S-A-f>", ":lua vim.lsp.buf.format()<CR>", s)        -- Format the current buffer using LSP

keymap("v", "<leader>t", ":!column -t -s '|' -o '|'<CR>")         -- format selection as table

-- keymap("n", "grn", "<cmd>lua vim.lsp.buf.rename()<CR>", opts)
keymap("n", "<leader>ln", ":lua vim.lsp.buf.rename()<CR>", s)      -- LSP Code Action ("gra")
-- keymap("n", "gra", "<cmd>lua vim.lsp.buf.code_action()<CR>", opts)
keymap("n", "<leader>la", ":lua vim.lsp.buf.code_action()<CR>", s) -- LSP Code Action ("gra")
-- keymap("n", "grr", "<cmd>lua vim.lsp.buf.references()<CR>", opts)
keymap("n", "<leader>lr", "<cmd>lua vim.lsp.buf.references()<CR>", opts)
-- keymap("n", "gri", "<cmd>lua vim.lsp.buf.implementation()<CR>", opts)
keymap("n", "<leader>li", "<cmd>lua vim.lsp.buf.implementation()<CR>", opts)
-- keymap("n", "grt", "<cmd>lua vim.lsp.buf.type_definition()<CR>", opts)
keymap("n", "<leader>lt", "<cmd>lua vim.lsp.buf.type_definition()<CR>", opts)
-- keymap("n", "g0", "<cmd>lua vim.lsp.buf.document_symbol()<CR>", opts)
-- CTRL-S is mapped in Insert mode to vim.lsp.buf.signature_help()
-- "an" and "in" are mapped in Visual mode to outer and inner incremental selections, respectively, using vim.lsp.buf.selection_range()

vim.keymap.set("n", "<leader>ld", function()
    vim.diagnostic.setqflist({
        open = true,
        severity = vim.diagnostic.severity.ERROR,
    })
end)

-- lsp.format
keymap("n", "<leader>lf", ":lua vim.lsp.buf.format()<CR>", s) -- Format the current buffer using LSP

-- vim.pack
keymap("n", "<leader>Pu", ":lua vim.pack.update()<CR>", opts) -- update plugins "pack update"
-- keymap("n", "<leader>Pm", ":Mason<CR>", opts)                 -- Open Mason

-- Close current buffer but keep window open
vim.keymap.set('n', '<leader>bx', function()
    local bufnr = vim.api.nvim_get_current_buf()
    vim.cmd('bprevious')               -- Go to previous buffer
    vim.cmd('silent! bdelete ' .. bufnr) -- Delete current buffer
end, { desc = 'Close current buffer (keep window open)' })

-- Close all buffers except current
vim.keymap.set('n', '<leader>bo', function()
    local current = vim.api.nvim_get_current_buf()
    for _, bufnr in ipairs(vim.api.nvim_list_bufs()) do
        if vim.api.nvim_buf_is_loaded(bufnr) and bufnr ~= current then
            vim.cmd('silent! bdelete ' .. bufnr)
        end
    end
end, { desc = 'Close all other buffers' })

vim.keymap.set("n", "<leader>lc", function()
    vim.lsp.document_color.color_presentation()
end, { desc = "Lsp Color format converter" })

-- Undotree
vim.keymap.set('n', '<leader>u', '<cmd>Undotree<cr>', { desc = 'Toggle UndoTree' })

-- Multicursor
vim.keymap.set('n', '<Esc>', function()
  local mc_ns = vim.api.nvim_create_namespace('nvim.multicursor')
  vim.api.nvim_buf_clear_namespace(0, mc_ns, 0, -1)
end, { desc = 'Clear built-in multicursors' })
