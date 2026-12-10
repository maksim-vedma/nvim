--- @diagnostic disable: undefined-global
local helpers = require("utils.snippets")

-- Only offer the file skeletons in an otherwise empty buffer (new file).
local function empty_buffer()
    local lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
    local cursor_row = vim.api.nvim_win_get_cursor(0)[1]
    for row, line in ipairs(lines) do
        if row ~= cursor_row and vim.trim(line) ~= "" then
            return false
        end
    end
    return true
end

-- `<?php` + strict types + PSR-4 namespace (from composer.json) + `<kind> <FileName>`.
-- `modifier` / `suffix` are optional editable defaults ("final ", ": string").
local function php_file(trig, kind, modifier, suffix)
    local nodes = {
        t({ "<?php", "", "declare(strict_types=1);", "" }),
        f(function()
            local ns = helpers.php_namespace()
            return ns and { "", "namespace " .. ns .. ";", "" } or { "" }
        end),
        t({ "", "" }),
    }
    local idx = 1
    if modifier then
        table.insert(nodes, i(idx, modifier))
        idx = idx + 1
    end
    table.insert(nodes, t(kind .. " "))
    table.insert(nodes, f(function() return helpers.resource_name() end))
    if suffix then
        table.insert(nodes, i(idx, suffix))
    end
    table.insert(nodes, t({ "", "{", "    " }))
    table.insert(nodes, i(0))
    table.insert(nodes, t({ "", "}" }))

    return s({ trig = trig, desc = "New PHP " .. kind .. " file" }, nodes, {
        condition = empty_buffer,
        show_condition = empty_buffer,
    })
end

return {
    s({ trig = "pecho", snippetType = "autosnippet" },
        {
            t("<?= "),
            i(1),
            t(" ?>"),
        }
    ),
    s({ trig = "pif", snippetType = "autosnippet" },
        {
            t({ "<?php if (" }), i(1, "condition"), t({ ") : ?>", "\t" }),
            i(2),
            t({ "", "<?php endif; ?>" })
        }
    ),
    s({ trig = "pel", snippetType = "autosnippet" },
        {
            t({ "<?php else : ?>" }),
        }
    ),
    s({ trig = "pfor", snippetType = "autosnippet" },
        {
            t({ "<?php foreach ($" }), i(1, "iter"), t({ " as $key => $" }), i(2, "item"), t({ ") : ?>", "\t" }),
            i(3),
            t({ "", "<?php endforeach; ?>" })
        }
    ),
    s({ trig = "pwhile", snippetType = "autosnippet" },
        {
            t({ "<?php while ($" }), i(1, "condition"), t({ ") : ?>", "\t" }),
            i(2),
            t({ "", "<?php endwhile; ?>" })
        }
    ),
    s({ trig = "pred" },
        {
            t({ "<pre>" }),
            t({ "<?php var_dump($" }),
            i(1, "data"),
            t({ "); ?>" }),
            t({ "</pre>" }),
        }
    ),
    s({ trig = "get(%w+)", regTrig = true, hidden = true },
        fmt([[
public function get{}(): {}
{{
    return $this->{};
}}
]], {
            f(function(_, snip)
                return helpers.capitalize(snip.captures[1])
            end),
            i(1, "mixed"),
            f(function(_, snip)
                return snip.captures[1] or ""
            end),
        })
    ),
    s({ trig = "set(%w+)", regTrig = true, hidden = true },
        fmt([[
public function set{}({} $value): static
{{
    $this->{} = $value;
    return $this;
}}
]], {
            f(function(_, snip)
                return helpers.capitalize(snip.captures[1])
            end),
            i(1, "mixed"),
            f(function(_, snip)
                return snip.captures[1] or ""
            end),
        })
    ),

    -- New-file skeletons (namespace from composer.json PSR-4)
    php_file("class", "class", "final "),
    php_file("interface", "interface"),
    php_file("trait", "trait"),
    php_file("enum", "enum", nil, ": string"),
}
