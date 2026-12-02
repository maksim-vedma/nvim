--- rust-analyzer LSP configuration
--- @see https://rust-analyzer.github.io/book/configuration.html
--- Loaded natively via vim.lsp.enable('rust-analyzer') in lua/plugins/lsp.lua.

---@param client vim.lsp.Client
---@param bufnr integer
local function reload_workspace(client, bufnr)
  client:request('rust-analyzer/reloadWorkspace', nil, function(err)
    if err then
      vim.notify(('[rust-analyzer] workspace reload failed: %s'):format(tostring(err)), vim.log.levels.ERROR)
      return
    end
    vim.notify('[rust-analyzer] Cargo workspace reloaded', vim.log.levels.INFO)
  end, bufnr)
end

---@type vim.lsp.Config
return {
  cmd = { 'rust-analyzer' },
  filetypes = { 'rust' },
  -- Neovim walks up from the buffer to find the root. Cargo can resolve a full
  -- workspace from a member's Cargo.toml, so no custom `cargo metadata` call needed.
  root_markers = { 'Cargo.toml', 'rust-project.json', '.git' },

  -- Neovim deep-merges this with blink.cmp's global (`*`) capabilities.
  capabilities = {
    experimental = {
      serverStatusNotification = true,
    },
  },

  -- Neovim 0.12 sends settings via workspace/didChangeConfiguration after
  -- initialize, so the old before_init/initializationOptions shim is unnecessary.
  settings = {
    ['rust-analyzer'] = {
      cargo = {
        features = 'all',
      },
      procMacro = {
        ignored = {
          leptos_macro = { 'server' },
        },
      },
    },
  },

  on_attach = function(client, bufnr)
    vim.api.nvim_buf_create_user_command(bufnr, 'LspCargoReload', function()
      reload_workspace(client, bufnr)
    end, { desc = 'Reload the current Cargo workspace' })
  end,
}
