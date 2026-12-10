return {
    -- custom colorsheme
    {
        "tjdevries/colorbuddy.nvim",
        config = function()
            -- vim.cmd.colorscheme("gruvbuddy")
            -- vim.cmd.colorscheme("hacker-dark")
        end,
    },
    {
        "navarasu/onedark.nvim",
        lazy = false,
        priority = 1000,
        config = function()
            function Od()
                require("onedark").setup({
                    -- style = 'warmer',
                    code_style = {
                        comments = "none",
                        keywords = "none",
                        functions = "none",
                        strings = "none",
                        variables = "none",
                    },
                    colors = {
                        bg0 = "#111111",
                        bg1 = "#000000",
                        -- grey = "#ffffff",
                    },
                    highlights = {
                        -- for unreadable comments
                        ["@comment"] = {
                            fg = "#8F96A3",
                            bg = "none",
                            sp = "none",
                            fmt = "none",
                        },
                    },
                })

                require("onedark").load()
            end

            function OneLight()
                require("onedark").setup({
                    style = "light",
                    code_style = {
                        comments = "none",
                        keywords = "none",
                        functions = "none",
                        strings = "none",
                        variables = "none",
                    },
                    colors = {
                        bg0 = "#ffffff",
                        bg1 = "#f0f0f0",
                    },
                })
                require("onedark").load()
            end

            -- follow the terminal (`theme light|dark` script): nvim sets 'background'
            -- from OSC 11 at startup; mode 2031 makes the terminal ping on change
            local loaded
            local function follow()
                local bg = vim.o.background
                if bg == loaded then return end
                loaded = bg
                vim.cmd("hi clear")
                if bg == "light" then OneLight() else Od() end
                vim.o.background = bg -- schemes may reset it
            end
            follow()
            vim.api.nvim_create_autocmd("OptionSet", {
                pattern = "background",
                nested = true,
                callback = function() vim.schedule(follow) end,
            })
            -- nvim drops its own OSC 11 watcher once a scheme sets 'background'
            vim.api.nvim_create_autocmd("TermResponse", {
                nested = true,
                callback = function(ev)
                    local r, g, b = ev.data.sequence:match("^\27%]11;rgba?:(%x+)/(%x+)/(%x+)")
                    if not r then return end
                    local c = function(x) return tonumber(x, 16) / (16 ^ #x - 1) end
                    local lum = 0.299 * c(r) + 0.587 * c(g) + 0.114 * c(b)
                    local bg = lum < 0.5 and "dark" or "light"
                    if vim.o.background ~= bg then vim.o.background = bg end
                end,
            })
            if #vim.api.nvim_list_uis() > 0 then vim.api.nvim_ui_send("\27[?2031h") end

            vim.api.nvim_set_keymap(
                "n",
                "<leader>td",
                ":hi clear | colorscheme onedark<CR>",
                { noremap = true, silent = true }
            )
            vim.api.nvim_set_keymap(
                "n",
                "<leader>tv",
                ":hi clear | colorscheme visual_studio_code<CR>",
                { noremap = true, silent = true }
            )

            vim.api.nvim_set_keymap(
                "n",
                "<leader>tl",
                ":hi clear | lua OneLight()<CR>",
                { noremap = true, silent = true }
            )
            vim.api.nvim_set_keymap("n", "<C-c>", ":hi clear | lua OneLight()<CR>", { noremap = true, silent = true })
        end,
    },
    {
        "askfiy/visual_studio_code",
        priority = 100,
        config = function()
            -- vim.cmd([[colorscheme visual_studio_code]])
        end,
    },
    {
        "nyoom-engineering/oxocarbon.nvim",
        priority = 100,
        config = function()
            -- vim.cmd([[colorscheme oxocarbon]])
        end,
    },
    {
        "folke/tokyonight.nvim",
        priority = 100,
        config = function()
            -- vim.cmd([[colorscheme tokyonight-night]])
        end,
    },
    {
        "RRethy/base16-nvim",
        priority = 100,
        config = function()
            -- vim.cmd([[colorscheme tokyonight]])
        end,
    },
}
