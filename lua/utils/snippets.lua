-- Small helpers shared by the LuaSnip snippet files in ~/.config/nvim/snippets.
local M = {}

--- Uppercase the first character of `s` ("article" -> "Article").
--- Safe for nil/empty strings; leaves multibyte first chars untouched.
---@param s string|nil
---@return string
function M.capitalize(s)
    if not s or s == "" then
        return ""
    end
    return (s:gsub("^%l", string.upper))
end

--- PascalCase name of the current buffer's file, without extension.
--- "my-article.tsx" -> "MyArticle"; "Name" for unnamed buffers.
---@return string
function M.resource_name()
    local name = vim.fn.expand("%:t:r")
    if name == "" then
        return "Name"
    end
    name = M.capitalize(name)
    name = name:gsub("%-(%l)", function(c)
        return c:upper()
    end)
    return name
end

--- PHP namespace of the current buffer, from the closest composer.json PSR-4
--- mappings (autoload + autoload-dev, longest matching directory wins).
--- "src/Service/Mailer.php" with { "App\\": "src/" } -> "App\Service".
--- nil when there is no composer.json or the file is outside every mapping.
---@return string|nil
function M.php_namespace()
    local dir = vim.fn.expand("%:p:h")
    local composer = vim.fs.find({ "composer.json" }, { upward = true, path = dir })[1]
    if not composer then
        return nil
    end

    local ok, data = pcall(function()
        return vim.json.decode(table.concat(vim.fn.readfile(composer), "\n"))
    end)
    if not ok or type(data) ~= "table" then
        return nil
    end

    local root = vim.fs.dirname(composer)
    local best, best_len
    for _, section in ipairs({ "autoload", "autoload-dev" }) do
        local psr4 = type(data[section]) == "table" and data[section]["psr-4"] or nil
        for prefix, paths in pairs(type(psr4) == "table" and psr4 or {}) do
            for _, path in ipairs(type(paths) == "table" and paths or { paths }) do
                local base = vim.fs.normalize(root .. "/" .. path):gsub("/+$", "")
                local rel = dir == base and "" or (vim.startswith(dir, base .. "/") and dir:sub(#base + 2))
                if rel and (not best_len or #base > best_len) then
                    local ns = prefix:gsub("\\+$", "")
                    if rel ~= "" then
                        ns = (ns ~= "" and ns .. "\\" or "") .. rel:gsub("/", "\\")
                    end
                    best, best_len = ns, #base
                end
            end
        end
    end

    if best == "" then
        return nil -- global namespace
    end
    return best
end

return M
