-- Zed-style code-action hint: shows an icon in the sign column of the cursor
-- line when the LSP server(s) offer a code action there.
-- Only runs in normal mode, debounced, and ignores `source.*` actions
-- (organize imports, fix all...) which most servers offer everywhere.
local M = {}

local ns = vim.api.nvim_create_namespace("code_action_hint")
local method = "textDocument/codeAction"

local config = {
    icon = "󱐋",
    hl = "CodeActionHint",
    delay = 250, -- ms after the cursor stops
    priority = 100, -- above diagnostic (10) and gitsigns (6) signs
    ignore_kinds = { "source" }, -- also ignores sub-kinds, e.g. "source.organizeImports"
}

local enabled = true
local timer = assert(vim.uv.new_timer())
local generation = 0 -- bumped on every cursor/buffer change; stale responses are dropped
local pending = {} -- [client] = request id
local shown -- { bufnr, row } of the visible hint

local function clear()
    if shown and vim.api.nvim_buf_is_valid(shown.bufnr) then
        vim.api.nvim_buf_clear_namespace(shown.bufnr, ns, 0, -1)
    end
    shown = nil
end

local function show(bufnr, row)
    clear()
    vim.api.nvim_buf_set_extmark(bufnr, ns, row, 0, {
        sign_text = config.icon,
        sign_hl_group = config.hl,
        priority = config.priority,
    })
    shown = { bufnr = bufnr, row = row }
end

-- Invalidate in-flight requests and responses.
local function invalidate()
    generation = generation + 1
    for client, id in pairs(pending) do
        pcall(client.cancel_request, client, id)
    end
    pending = {}
end

local function counts(action)
    if action.disabled then return false end
    local kind = action.kind
    if not kind then return true end -- plain Command, or server didn't say
    for _, ignored in ipairs(config.ignore_kinds) do
        if kind == ignored or vim.startswith(kind, ignored .. ".") then return false end
    end
    return true
end

local function update()
    invalidate()
    local gen = generation

    if not enabled or vim.api.nvim_get_mode().mode ~= "n" then return clear() end
    local bufnr = vim.api.nvim_get_current_buf()
    local clients = vim.lsp.get_clients({ bufnr = bufnr, method = method })
    if #clients == 0 then return clear() end

    local row = vim.api.nvim_win_get_cursor(0)[1] - 1
    local remaining, found = #clients, false

    local function on_done(has_action)
        remaining = remaining - 1
        if gen ~= generation or found then return end
        if has_action then
            found = true
            show(bufnr, row)
        elseif remaining == 0 then
            clear()
        end
    end

    for _, client in ipairs(clients) do
        local params = vim.lsp.util.make_range_params(0, client.offset_encoding)
        -- Diagnostics of this client on the line (push and pull namespaces),
        -- so the server can offer the matching quick fixes.
        local diagnostics = vim.diagnostic.get(bufnr, {
            lnum = row,
            namespace = {
                vim.lsp.diagnostic.get_namespace(client.id, false),
                vim.lsp.diagnostic.get_namespace(client.id, true),
            },
        })
        params.context = {
            diagnostics = vim.lsp.diagnostic.from(diagnostics),
            triggerKind = vim.lsp.protocol.CodeActionTriggerKind.Automatic,
        }

        local ok, id = client:request(method, params, function(err, result)
            pending[client] = nil
            local has_action = false
            for _, action in ipairs((not err and result) or {}) do
                if counts(action) then
                    has_action = true
                    break
                end
            end
            on_done(has_action)
        end, bufnr)

        if ok and id then
            pending[client] = id
        else
            on_done(false)
        end
    end
end

-- Cursor/buffer changed: drop the hint if it's on another line, then debounce.
local function schedule()
    invalidate()
    if shown then
        local row = vim.api.nvim_win_get_cursor(0)[1] - 1
        if shown.bufnr ~= vim.api.nvim_get_current_buf() or shown.row ~= row then clear() end
    end
    timer:stop()
    timer:start(config.delay, 0, vim.schedule_wrap(update))
end

local function stop()
    timer:stop()
    invalidate()
    clear()
end

function M.toggle()
    enabled = not enabled
    if enabled then update() else stop() end
    vim.notify("Code action hint " .. (enabled and "enabled" or "disabled"))
end

function M.setup(opts)
    config = vim.tbl_deep_extend("force", config, opts or {})

    local function set_hl()
        vim.api.nvim_set_hl(0, "CodeActionHint", { link = "DiagnosticWarn", default = true })
    end
    set_hl()

    local group = vim.api.nvim_create_augroup("CodeActionHint", { clear = true })
    vim.api.nvim_create_autocmd("ColorScheme", { group = group, callback = set_hl })
    vim.api.nvim_create_autocmd({ "CursorMoved", "InsertLeave", "BufEnter", "TextChanged" }, {
        group = group,
        callback = function()
            if enabled then schedule() end
        end,
    })
    vim.api.nvim_create_autocmd({ "InsertEnter", "BufLeave", "LspDetach" }, {
        group = group,
        callback = stop,
    })

    vim.api.nvim_create_user_command("CodeActionHintToggle", M.toggle, { desc = "Toggle code action hint" })
end

return M
