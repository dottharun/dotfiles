-- print("hello from autocmd")

local augroup = vim.api.nvim_create_augroup
local autocmd = vim.api.nvim_create_autocmd

local trailing_group = augroup("trailingWhiteSpace", {})
local yank_group = augroup("HighlightYank", {})
local lsp_group = augroup("MyLSP", {})
local gitignore_group = augroup("GitIgnoreCheck", {})
local comment_correction_group = augroup("CommentCorrection", {})
local markdown_wrap_group = augroup("MarkdownWrap", {})
local markdown_link_hover_group = augroup("MarkdownLinkHover", {})

local function is_buffer_gitignored(buffer_number)
    local file_path = vim.api.nvim_buf_get_name(buffer_number)
    local obj = vim.system({ "git", "check-ignore", file_path, "-q" }, { text = true }):wait()
    -- print("obj: ", vim.inspect(obj))
    return obj.code == 0
end

autocmd("BufEnter", {
    group = comment_correction_group,
    pattern = "*",
    command = "set formatoptions-=cro",
})

autocmd("BufReadPost", {
    group = gitignore_group,
    callback = function(e)
        if is_buffer_gitignored(e.buf) then
            vim.bo.readonly = true
            print("File is git-ignored and opened in read-only mode")
        end
    end,
})

-- soft wrap for markdown only (other filetypes keep global nowrap)
-- showbreak/breakindent values are what render-markdown wants for quote.repeat_linebreak
autocmd("FileType", {
    group = markdown_wrap_group,
    pattern = "markdown",
    callback = function()
        vim.opt_local.wrap = true
        vim.opt_local.linebreak = true
        vim.opt_local.breakindent = true
        vim.opt_local.breakindentopt = ""
        vim.opt_local.showbreak = "  "
    end,
})

-- browser-like hover: show link url in a float below the cursor (urls are concealed)
autocmd("CursorHold", {
    group = markdown_link_hover_group,
    pattern = "*",
    callback = function()
        if vim.bo.filetype ~= "markdown" then
            return
        end
        local ok, node = pcall(vim.treesitter.get_node, { ignore_injections = false })
        if not ok then
            return
        end
        while node and node:type() ~= "inline_link" and node:type() ~= "image" do
            node = node:parent()
        end
        if not node then
            return
        end
        for child in node:iter_children() do
            if child:type() == "link_destination" then
                vim.lsp.util.open_floating_preview({ vim.treesitter.get_node_text(child, 0) }, "text", {
                    border = "rounded",
                    focusable = false,
                    focus_id = "md_link_hover",
                    close_events = { "CursorMoved", "InsertEnter", "BufLeave" },
                })
                return
            end
        end
    end,
})

autocmd("TextYankPost", {
    group = yank_group,
    pattern = "*",
    callback = function()
        vim.highlight.on_yank({
            higroup = "IncSearch",
            timeout = 40,
        })
    end,
})

-- autocmd("TextChanged", {
--     group = yank_group,
--     pattern = "*",
--     callback = function(ev)
--         vim.highlight.range({
--             buffer = ev.buf,
--             ns = "nice",
--             higroup = "IncSearch",
--             start = "'[",
--             finish = "']",
--             {
--                 -- regtype = "v", -- TODO
--                 -- inclusive = true,
--                 -- priority = opts.priority or M.priorities.user,
--                 timeout = 150,
--             },
--         })
--     end,
-- })

autocmd({ "BufWritePre" }, {
    group = trailing_group,
    pattern = "*",
    command = "%s/\\s\\+$//e",
})

autocmd("LspAttach", {
    group = lsp_group,
    callback = function(e)
        local opts = { buffer = e.buf }
        -- vim.keymap.set("n", "gd", function() vim.lsp.buf.definition() end, opts)   --shows nodemodules in quickfix

        vim.keymap.set("n", "gR", function()
            vim.lsp.buf.references()
        end, opts)

        vim.keymap.set("n", "gd", "<cmd>Telescope lsp_definitions<CR>", opts)
        vim.keymap.set("n", "gr", "<cmd>Telescope lsp_references<CR>", opts)
        vim.keymap.set("n", "gi", "<cmd>Telescope lsp_implementations<CR>", opts)

        -- vim.keymap.set('n', 'gi', function() vim.lsp.buf.implementation() end, opts)   --going to quickfix list which i dont like

        vim.keymap.set("n", "K", function()
            vim.lsp.buf.hover()
        end, opts)
        vim.keymap.set("n", "[d", function()
            vim.diagnostic.goto_next()
        end, opts)
        vim.keymap.set("n", "]d", function()
            vim.diagnostic.goto_prev()
        end, opts)

        -- vim.keymap.set("n", "<leader>vws", function() vim.lsp.buf.workspace_symbol() end, opts)
        vim.keymap.set("n", "<leader>vss", "<cmd>Telescope lsp_workspace_symbols<CR>", opts)
        vim.keymap.set("n", "<leader>vsd", "<cmd>Telescope lsp_dynamic_workspace_symbols<CR>", opts)
        vim.keymap.set("n", "gs", "<cmd>Telescope lsp_workspace_symbols<CR>", opts)
        vim.keymap.set("n", "gy", "<cmd>Telescope lsp_dynamic_workspace_symbols<CR>", opts)
        vim.keymap.set("n", "gw", "<cmd>Telescope lsp_dynamic_workspace_symbols<CR>", opts)

        vim.keymap.set("n", "<leader>vd", function()
            vim.diagnostic.open_float()
        end, opts)
        -- TODO: using telescope preview plugin
        -- vim.keymap.set("n", "<leader>vca", function()
        --     vim.lsp.buf.code_action()
        -- end, opts)
        vim.keymap.set("n", "<leader>vrr", function()
            vim.lsp.buf.references()
        end, opts)
        vim.keymap.set("n", "<leader>vrn", function()
            vim.lsp.buf.rename()
        end, opts)
        -- TODO: find if this even works
        vim.keymap.set("i", "<C-p>", function()
            vim.lsp.buf.signature_help()
        end, opts)

        vim.keymap.set("n", "<leader>vh", function()
            vim.lsp.inlay_hint.enable(not vim.lsp.inlay_hint.is_enabled())
        end, opts)
    end,
})
