vim.pack.add({
    { src = "https://github.com/nvim-mini/mini.pick" },
})

-- Centered on screen
local win_config = function()
  local height = math.floor(0.618 * vim.o.lines)
  local width = math.floor(0.618 * vim.o.columns)
  return {
    anchor = 'NW', height = height, width = width,
    row = math.floor(0.5 * (vim.o.lines - height)),
    col = math.floor(0.5 * (vim.o.columns - width)),
  }
end

require('mini.pick').setup({
    -- Window related options
    window = {
        -- Float window config (table or callable returning it)
        config = win_config,

        -- String to use as caret in prompt
        -- prompt_caret = '▏',
        prompt_caret = '█',

        -- String to use as prefix in prompt
        prompt_prefix = '> ',
    },
})

-- The floating surface now has a solid background (see colorscheme.lua), which
-- makes the default CursorLine-based current row almost invisible. Reuse the
-- popup-selection tone so the selected item stays distinct, still borderless.
local function picker_selection()
    vim.api.nvim_set_hl(0, 'MiniPickMatchCurrent', { link = 'PmenuSel' })
end
picker_selection()
vim.api.nvim_create_autocmd('ColorScheme', { callback = picker_selection })

local MiniPick = require('mini.pick')
local pickers = require('utils.pickers')

-- Keep mini.pick as vim.ui.select, but show code actions in a small popup at the cursor.
vim.ui.select = pickers.ui_select

-- Custom pickers, also available as `:Pick <name>`.
MiniPick.registry.git_conflicts = pickers.git_conflicts
MiniPick.registry.md_headings = pickers.md_headings
MiniPick.registry.lsp_symbols = pickers.lsp_symbols
MiniPick.registry.symbols = pickers.symbols

local opt = { silent = true }

vim.keymap.set('n', '<leader>f', ":Pick files<CR>", opt) -- Duplicate is intentionnal - defaults to Pick git files
vim.keymap.set('n', '<leader>ff', ":Pick files<CR>", opt)
vim.keymap.set('n', '<leader>fF', ":Pick files tool='git'<CR>", opt)
vim.keymap.set('n', '<leader>fd', ":Pick buffers<CR>", opt) -- "fd" simply because it's faster to write than "fb"
vim.keymap.set('n', '<leader>fg', ":Pick grep<CR>", opt)
vim.keymap.set('n', '<leader>fl', ":Pick grep_live<CR>", opt)
vim.keymap.set('n', '<leader>fh', ":Pick help<CR>", opt)
vim.keymap.set('n', '<leader>fm', ":Pick md_headings<CR>", opt)
vim.keymap.set('n', '<leader>fc', ":Pick git_conflicts<CR>", { silent = true, desc = "Git conflict files" })
vim.keymap.set('n', '<leader>fs', ":Pick symbols<CR>", { silent = true, desc = "Pick symbols/headings" })

-- trying out picker on ";"
vim.keymap.set('n', ';f', ":Pick files<CR>", opt)
vim.keymap.set('n', ';F', ":Pick files tool='git'<CR>", opt)
vim.keymap.set('n', ';d', ":Pick buffers<CR>", opt)
vim.keymap.set('n', ';g', ":Pick grep<CR>", opt)
vim.keymap.set('n', ';l', ":Pick grep_live<CR>", opt)
vim.keymap.set('n', ';h', ":Pick help<CR>", opt)
vim.keymap.set('n', ';m', ":Pick md_headings<CR>", opt)
vim.keymap.set('n', ';c', ":Pick git_conflicts<CR>", { silent = true, desc = "Git conflict files" })
vim.keymap.set('n', ';s', ":Pick symbols<CR>", { silent = true, desc = "Pick symbols/headings" })
