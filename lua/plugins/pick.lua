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

-- Keep mini.pick as the default vim.ui.select, but show code actions in a
-- small cursor-relative popup (instead of the large centered picker).
local ui_select = vim.ui.select

---@diagnostic disable-next-line: duplicate-set-field
vim.ui.select = function(items, opts, on_choice)
    local kind = (opts and opts.kind) or ""
    local is_code_action = kind == "codeaction" or kind:find("codeaction", 1, true) ~= nil

    if is_code_action then
        local height = math.max(1, math.min(#items, 10))
        local width = math.min(80, math.max(40, math.floor(vim.o.columns * 0.4)))
        return ui_select(items, opts, on_choice, {
            window = {
                config = {
                    relative = "cursor",
                    anchor = "NW",
                    row = 1,
                    col = 0,
                    width = width,
                    height = height,
                },
            },
        })
    end

    return ui_select(items, opts, on_choice)
end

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

-- LSP document symbols picker (classes, methods, functions, fields, etc.).
-- Uses the current buffer's attached LSP server(s).
local function lsp_document_symbols()
  local bufnr = vim.api.nvim_get_current_buf()
  local clients = vim.lsp.get_clients({ bufnr = bufnr, method = 'textDocument/documentSymbol' })
  if #clients == 0 then
    vim.notify('No LSP client with document symbols for current buffer', vim.log.levels.WARN)
    return
  end

  local params = { textDocument = vim.lsp.util.make_text_document_params(bufnr) }
  local client = clients[1]
  local response = client:request_sync('textDocument/documentSymbol', params, 2000, bufnr)
  local result = response and response.result or nil
  if not result or vim.tbl_isempty(result) then
    vim.notify('No LSP symbols found in current buffer', vim.log.levels.INFO)
    return
  end

  -- Flatten DocumentSymbol[] (hierarchical) so we can indent nested symbols.
  local function flatten(symbols, out, depth)
    for _, s in ipairs(symbols) do
      local range = s.selectionRange or s.range or s.location and s.location.range
      local start = range and range.start or { line = 0, character = 0 }
      table.insert(out, {
        name = s.name or '',
        kind = vim.lsp.protocol.SymbolKind[s.kind] or tostring(s.kind or ''),
        lnum = start.line + 1,
        col = start.character + 1,
        depth = depth,
      })
      if s.children and #s.children > 0 then
        flatten(s.children, out, depth + 1)
      end
    end
    return out
  end

  local flat = {}
  if result[1] and result[1].range then
    -- DocumentSymbol[]
    flatten(result, flat, 0)
  else
    -- SymbolInformation[] (no hierarchy, but may include containerName)
    local items = vim.lsp.util.symbols_to_items(result, bufnr, client.offset_encoding or 'utf-16')
    for i, item in ipairs(items) do
      local name = (item.text or ''):gsub('^%[.-%]%s*', '')
      local kind = item.kind or ''
      local src = result[i] or {}
      local depth = (src.containerName and src.containerName ~= '') and 1 or 0
      -- Fallback heuristic when no containerName is provided.
      if depth == 0 then
        local member_kinds = {
          Method = true, Property = true, Field = true, Constructor = true,
          EnumMember = true, Operator = true,
        }
        if member_kinds[kind] then depth = 1 end
      end
      table.insert(flat, { name = name, kind = kind, lnum = item.lnum, col = item.col, depth = depth })
    end
  end

  local bufname = vim.api.nvim_buf_get_name(bufnr)
  local max_width = 0
  local display = {}
  for _, s in ipairs(flat) do
    local indent = string.rep('  ', s.depth)
    local label = string.format('%s%s', indent, s.name)
    max_width = math.max(max_width, vim.api.nvim_strwidth(label))
    table.insert(display, { symbol = s, label = label })
  end

  local kind_hl = {
    Class = 'Type',
    Struct = 'Type',
    Interface = 'Type',
    Enum = 'Type',
    Module = 'Type',
    Namespace = 'Type',
    Package = 'Type',
    Method = 'Function',
    Function = 'Function',
    Constructor = 'Function',
    Field = 'Identifier',
    Property = 'Identifier',
    Variable = 'Identifier',
    Constant = 'Constant',
  }

  local items = {}
  for _, d in ipairs(display) do
    local s = d.symbol
    local padding = string.rep(' ', math.max(1, max_width - vim.api.nvim_strwidth(d.label)))
    local kind = s.kind or ''
    table.insert(items, {
      text = kind ~= '' and string.format('%s%s %s', d.label, padding, kind) or d.label,
      bufnr = bufnr,
      path = bufname,
      lnum = s.lnum,
      col = s.col,
      kind = kind,
      hl = kind_hl[kind] or 'MiniPickNormal',
    })
  end

  return MiniPick.start({
    source = {
      name = 'LSP symbols',
      items = items,
      show = function(buf_id, items_to_show, query)
        local lines = {}
        for _, it in ipairs(items_to_show) do
          table.insert(lines, it.text)
        end
        vim.api.nvim_buf_set_lines(buf_id, 0, -1, false, lines)

        local ns = vim.api.nvim_create_namespace('minipick_lsp_symbols')
        vim.api.nvim_buf_clear_namespace(buf_id, ns, 0, -1)
        for i, it in ipairs(items_to_show) do
          local kind = it.kind or ''
          if kind ~= '' then
            -- highlight trailing kind label
            local line = lines[i] or ''
            local s_start = #line - #kind
            if s_start >= 0 then
              pcall(vim.api.nvim_buf_add_highlight, buf_id, ns, it.hl or 'Comment', i - 1, s_start, #line)
            end
          end
        end
      end,
      -- Keep document order while fuzzy filtering.
      match = function(stritems, inds, query)
        return MiniPick.default_match(stritems, inds, query, { preserve_order = true })
      end,
    },
  })
end

local function pick_symbols()
  if vim.bo.filetype == 'markdown' then
    MiniPick.registry.md_headings()
    return
  end

  local clients = vim.lsp.get_clients({ bufnr = 0, method = 'textDocument/documentSymbol' })
  if #clients > 0 then
    lsp_document_symbols()
    return
  end

  vim.notify('No markdown headings or LSP symbols available for this buffer', vim.log.levels.WARN)
end

MiniPick.registry.lsp_symbols = lsp_document_symbols
MiniPick.registry.symbols = pick_symbols

-- Symbols picker: markdown headings in markdown buffers, LSP symbols elsewhere.
vim.keymap.set('n', ';s', pick_symbols, { desc = 'Pick symbols/headings' })
vim.keymap.set('n', '<leader>fs', pick_symbols, { desc = 'Pick symbols/headings' })
