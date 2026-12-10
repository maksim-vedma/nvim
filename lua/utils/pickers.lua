-- Custom mini.pick pickers: git conflicts, markdown headings, LSP document
-- symbols, plus a cursor-relative vim.ui.select for code actions and colour
-- presentations.
-- Wired up (registry + keymaps) in lua/plugins/pick.lua.
local MiniPick = require("mini.pick")

local M = {}

-- Fuzzy filter while keeping the items' original (document) order.
local function match_in_order(stritems, inds, query)
    return MiniPick.default_match(stritems, inds, query, { preserve_order = true })
end

-- vim.ui.select ---------------------------------------------------------------

-- Small popup under the cursor, shared by every compact picker below.
local function cursor_popup_start_opts(items)
    return {
        window = {
            config = {
                relative = "cursor",
                anchor = "NW",
                row = 1,
                col = 0,
                width = math.min(80, math.max(40, math.floor(vim.o.columns * 0.4))),
                height = math.max(1, math.min(#items, 10)),
            },
        },
    }
end

-- vim.ui.select() kinds that should use the compact cursor popup instead of the
-- large centered picker (code actions, and the document colour presentation
-- opened by <leader>lc).
local compact_select_kinds = { "codeaction", "color_presentation" }

-- Same as MiniPick.ui_select, but compact kinds open in a small popup under the
-- cursor instead of the large centered picker.
function M.ui_select(items, opts, on_choice)
    local kind = (opts and opts.kind) or ""
    for _, compact_kind in ipairs(compact_select_kinds) do
        if kind:find(compact_kind, 1, true) then
            return MiniPick.ui_select(items, opts, on_choice, cursor_popup_start_opts(items))
        end
    end

    return MiniPick.ui_select(items, opts, on_choice)
end

-- Git conflicts ---------------------------------------------------------------

function M.git_conflicts()
    local files = vim.fn.systemlist({ "git", "diff", "--name-only", "--diff-filter=U" })
    if vim.v.shell_error ~= 0 then
        vim.notify("Git conflicts: not a git repository", vim.log.levels.WARN)
        return
    end

    return MiniPick.start({ source = { name = "Git Conflicts", items = files } })
end

-- Markdown headings -----------------------------------------------------------

-- All headings (ATX and setext) of a buffer in document order, indented by
-- level. Skips front matter and fenced code blocks. Works on unsaved buffers.
local function markdown_headings(bufnr)
    local lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
    local items, fence, prev_line = {}, nil, ""
    local in_frontmatter = lines[1] == "---"

    local function add(lnum, level, title)
        table.insert(items, {
            bufnr = bufnr,
            lnum = lnum,
            text = string.rep("  ", level - 1) .. title,
            level = level,
        })
    end

    for lnum, line in ipairs(lines) do
        if in_frontmatter and lnum == 1 then
            -- The opening '---' delimiter is not a heading underline.
        elseif in_frontmatter then
            if line:match("^%s*%-%-%-%s*$") or line:match("^%s*%.%.%.%s*$") then
                in_frontmatter = false
                prev_line = ""
            end
        else
            local fence_marker = line:match("^%s*(```+)") or line:match("^%s*(~~~+)")
            if fence_marker then
                local marker = fence_marker:sub(1, 1)
                if fence == nil then
                    fence = { char = marker, len = #fence_marker }
                elseif marker == fence.char and #fence_marker >= fence.len then
                    fence = nil
                end
            elseif fence == nil then
                local hashes, title = line:match("^%s*(#+)%s+(.-)%s*$")
                if hashes and #hashes <= 6 then
                    title = title:gsub("%s+#+%s*$", "")
                    if title ~= "" then add(lnum, #hashes, title) end
                else
                    local level = line:match("^%s*(=+)%s*$") and 1
                        or (line:match("^%s*(%-+)%s*$") and 2 or nil)
                    local is_setext_title = prev_line ~= ""
                        and not prev_line:match("^%s*#+%s")
                        and not prev_line:match("^%s*[`~]")
                        and not prev_line:match("^%s*[=%-]+%s*$")
                    if level and is_setext_title then
                        add(lnum - 1, level, vim.trim(prev_line))
                    end
                end
            end
            prev_line = line
        end
    end

    return items
end

function M.md_headings()
    local bufnr = vim.api.nvim_get_current_buf()
    if vim.bo[bufnr].filetype ~= "markdown" then
        vim.notify("Markdown headings: current buffer is not markdown", vim.log.levels.WARN)
        return
    end

    local items = markdown_headings(bufnr)
    if #items == 0 then
        vim.notify("No markdown headings found in current buffer", vim.log.levels.INFO)
        return
    end

    return MiniPick.start({
        source = { name = "Markdown headings", items = items, match = match_in_order },
    })
end

-- LSP document symbols --------------------------------------------------------

local symbols_ns = vim.api.nvim_create_namespace("minipick_lsp_symbols")
local symbols_method = "textDocument/documentSymbol"

-- Icon + highlight group for an LSP kind, from mini.icons when available.
local function kind_decor(kind)
    if _G.MiniIcons then
        local glyph, hl = MiniIcons.get("lsp", kind:lower())
        return glyph, hl
    end
    return "", "Comment"
end

-- Flatten DocumentSymbol[] (hierarchical) or SymbolInformation[] (flat, with
-- optional containerName) into one list in document order, keeping depth.
local function flatten(symbols, out, depth)
    for _, s in ipairs(symbols) do
        local range = s.selectionRange or s.range or s.location.range
        table.insert(out, {
            name = s.name or "",
            kind = vim.lsp.protocol.SymbolKind[s.kind] or tostring(s.kind or ""),
            pos = range.start,
            depth = (s.containerName or "") ~= "" and 1 or depth,
        })
        if s.children then flatten(s.children, out, depth + 1) end
    end
    return out
end

-- Picker items: "<indent><icon> <name>   <Kind>" with an aligned kind column.
local function make_symbol_items(bufnr, symbols, encoding)
    local flat = flatten(symbols, {}, 0)
    local lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)

    local max_width = 0
    for _, s in ipairs(flat) do
        s.icon, s.hl = kind_decor(s.kind)
        s.indent = string.rep("  ", s.depth)
        s.label = s.indent .. (s.icon ~= "" and (s.icon .. " ") or "") .. s.name
        max_width = math.max(max_width, vim.api.nvim_strwidth(s.label))
    end

    local items = {}
    for _, s in ipairs(flat) do
        local line = lines[s.pos.line + 1] or ""
        -- LSP columns are in the client's offset encoding (usually UTF-16), not bytes.
        local ok, byte_col = pcall(vim.str_byteindex, line, encoding, s.pos.character, false)
        local padding = string.rep(" ", max_width - vim.api.nvim_strwidth(s.label) + 1)
        table.insert(items, {
            text = s.label .. padding .. s.kind,
            bufnr = bufnr,
            lnum = s.pos.line + 1,
            col = (ok and byte_col or s.pos.character) + 1,
            kind = s.kind,
            icon = s.icon,
            icon_col = #s.indent,
            hl = s.hl,
        })
    end
    return items
end

-- Default rendering (keeps match highlighting) + coloured icon and kind label.
local function show_symbols(buf_id, items, query)
    MiniPick.default_show(buf_id, items, query)
    vim.api.nvim_buf_clear_namespace(buf_id, symbols_ns, 0, -1)
    for i, it in ipairs(items) do
        local len = #it.text
        vim.api.nvim_buf_set_extmark(buf_id, symbols_ns, i - 1, len - #it.kind,
            { end_col = len, hl_group = it.hl, priority = 200 })
        if it.icon ~= "" then
            vim.api.nvim_buf_set_extmark(buf_id, symbols_ns, i - 1, it.icon_col,
                { end_col = it.icon_col + #it.icon, hl_group = it.hl, priority = 200 })
        end
    end
end

-- Ask clients one after another until one returns symbols (avoids duplicates
-- from merging several servers).
local function request_symbols(bufnr, clients, i, on_result)
    local client = clients[i]
    if not client then return on_result(nil) end
    local params = { textDocument = vim.lsp.util.make_text_document_params(bufnr) }
    client:request(symbols_method, params, function(err, result)
        if err or not result or vim.tbl_isempty(result) then
            return request_symbols(bufnr, clients, i + 1, on_result)
        end
        on_result(result, client)
    end, bufnr)
end

-- Async: the picker opens once a server answers.
function M.lsp_symbols()
    local bufnr = vim.api.nvim_get_current_buf()
    local clients = vim.lsp.get_clients({ bufnr = bufnr, method = symbols_method })
    if #clients == 0 then
        vim.notify("No LSP client with document symbols for current buffer", vim.log.levels.WARN)
        return
    end

    request_symbols(bufnr, clients, 1, function(result, client)
        if not result then
            vim.notify("No LSP symbols found in current buffer", vim.log.levels.INFO)
            return
        end
        if not vim.api.nvim_buf_is_valid(bufnr) then return end

        MiniPick.start({
            source = {
                name = "LSP symbols",
                items = make_symbol_items(bufnr, result, client.offset_encoding or "utf-16"),
                show = show_symbols,
                match = match_in_order,
            },
        })
    end)
end

-- Symbols: markdown headings in markdown buffers, LSP symbols elsewhere.
function M.symbols()
    if vim.bo.filetype == "markdown" then
        return M.md_headings()
    end
    return M.lsp_symbols()
end

return M
