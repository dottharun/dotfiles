-- in-buffer markdown rendering; raw text only on the cursor line in insert mode
-- mermaid, images and math are drawn by snacks.image (see image.lua)
return {
    "MeanderingProgrammer/render-markdown.nvim",
    ft = { "markdown" },
    dependencies = { "nvim-treesitter/nvim-treesitter" },
    keys = {
        { "<leader>mr", "<cmd>RenderMarkdown toggle<CR>", desc = "[m]arkdown [r]ender toggle" },
    },
    opts = {
        -- enabled by default; normal mode fully rendered (cursor line too),
        -- insert mode rendered except the line being edited
        render_modes = { "n", "c", "t", "i" },
        anti_conceal = { enabled = true, disabled_modes = { "n", "c", "t" } },
        -- keep treesitter conceal (link urls, ** markers) on cursor line in normal/cmdline
        win_options = { concealcursor = { rendered = "nc" } },
        heading = {
            sign = false,
            icons = { "" },
            position = "inline",
            width = "block",
            left_pad = 1,
            right_pad = 2,
        },
        code = {
            sign = false,
            language_icon = false,
            width = "block",
            right_pad = 2,
        },
        link = { enabled = false }, -- no icons; treesitter conceal still hides urls
        checkbox = {
            unchecked = { icon = "□ " },
            checked = { icon = "■ " },
        },
        quote = { repeat_linebreak = true }, -- quote/callout bar continues on wrapped lines
        pipe_table = { preset = "round", wrap = true }, -- wide tables wrap per cell
        latex = { enabled = false }, -- snacks + tectonic renders math as images
    },
}
