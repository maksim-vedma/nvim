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
local opt = { silent = true }

vim.keymap.set('n', '<leader>f', ":Pick files<CR>", opt) -- Duplicate is intentionnal - defaults to Pick git files
vim.keymap.set('n', '<leader>ff', ":Pick files<CR>", opt)
vim.keymap.set('n', '<leader>fF', ":Pick files tool='git'<CR>", opt)
vim.keymap.set('n', '<leader>fd', ":Pick buffers<CR>", opt) -- "fd" simply because it's faster to write than "fb"
vim.keymap.set('n', '<leader>fg', ":Pick grep<CR>", opt)
vim.keymap.set('n', '<leader>fl', ":Pick grep_live<CR>", opt)
vim.keymap.set('n', '<leader>fh', ":Pick help<CR>", opt)
vim.keymap.set('n', '<leader>fm', ":Pick md_headings<CR>", opt)

-- trying out picker on ";"
vim.keymap.set('n', ';f', ":Pick files<CR>", opt)
vim.keymap.set('n', ';F', ":Pick files tool='git'<CR>", opt)
vim.keymap.set('n', ';d', ":Pick buffers<CR>", opt) -- "fd" simply because it's faster to write than "fb"
vim.keymap.set('n', ';g', ":Pick grep<CR>", opt)
vim.keymap.set('n', ';l', ":Pick grep_live<CR>", opt)
vim.keymap.set('n', ';h', ":Pick help<CR>", opt)
vim.keymap.set('n', ';m', ":Pick md_headings<CR>", opt)


local MiniPick = require('mini.pick')

local function git_conflict_files()
  local handle = io.popen("git diff --name-only --diff-filter=U")
  if not handle then return {} end

  local result = handle:read("*a")
  handle:close()

  local files = {}
  for file in result:gmatch("[^\r\n]+") do
    table.insert(files, file)
  end

  return files
end

local function pick_git_conflicts()
  MiniPick.start({
    source = {
      name = "Git Conflicts",
      items = git_conflict_files,
      choose = MiniPick.default_choose,
      -- choose = function(item)
      --   if item then
      --     vim.cmd('edit ' .. vim.fn.fnameescape(item))
      --   end
      -- end,
    },
  })
end

vim.keymap.set("n", "<leader>fc", pick_git_conflicts, { desc = "Git conflict files" })

-- Markdown headings picker: lists all headings of the current buffer in
-- document order, indented by level. Works on unsaved buffers as well.
local function markdown_headings()
  local bufnr = vim.api.nvim_get_current_buf()
  if vim.bo[bufnr].filetype ~= 'markdown' then
    vim.notify('Markdown headings: current buffer is not markdown', vim.log.levels.WARN)
    return nil
  end

  local lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
  local items, fence, prev_line = {}, nil, ''
  local in_frontmatter = lines[1] == '---'

  for lnum, line in ipairs(lines) do
    if in_frontmatter and lnum == 1 then
      -- The opening '---' delimiter is not a heading underline.
    elseif in_frontmatter then
      if line:match('^%s*%-%-%-%s*$') or line:match('^%s*%.%.%.%s*$') then
        in_frontmatter = false
        prev_line = ''
      end
    else
      local fence_marker = line:match('^%s*(```+)') or line:match('^%s*(~~~+)')
      if fence_marker then
        local marker = fence_marker:sub(1, 1)
        if fence == nil then
          fence = { char = marker, len = #fence_marker }
        elseif marker == fence.char and #fence_marker >= fence.len then
          fence = nil
        end
      elseif fence == nil then
        local hashes, title = line:match('^%s*(#+)%s+(.-)%s*$')
        if hashes and #hashes <= 6 then
          title = title:gsub('%s+#+%s*$', '')
          if title ~= '' then
            table.insert(items, {
              bufnr = bufnr,
              lnum = lnum,
              text = string.rep('  ', #hashes - 1) .. title,
              level = #hashes,
            })
          end
        else
          local level = line:match('^%s*(=+)%s*$') and 1
            or (line:match('^%s*(%-+)%s*$') and 2 or nil)
          local is_setext_title = prev_line ~= ''
            and not prev_line:match('^%s*#+%s')
            and not prev_line:match('^%s*[`~]')
            and not prev_line:match('^%s*[=%-]+%s*$')
          if level and is_setext_title then
            table.insert(items, {
              bufnr = bufnr,
              lnum = lnum - 1,
              text = string.rep('  ', level - 1) .. vim.trim(prev_line),
              level = level,
            })
          end
        end
      end
      prev_line = line
    end
  end

  return items
end

MiniPick.registry.md_headings = function()
  local items = markdown_headings()
  if items == nil then return end
  if #items == 0 then
    vim.notify('No markdown headings found in current buffer', vim.log.levels.INFO)
    return
  end

  return MiniPick.start({
    source = {
      name = 'Markdown headings',
      items = items,
      -- Keep document order while fuzzy filtering the titles.
      match = function(stritems, inds, query)
        return MiniPick.default_match(stritems, inds, query, { preserve_order = true })
      end,
    },
  })
end
