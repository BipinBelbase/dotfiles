-- Keep the existing Which-Key menu. Load the native CLI helper only on a keypress.
return {
    {
        "folke/which-key.nvim",
        opts = { spec = { { "<leader>a", group = "AI", mode = { "n", "x" } } } },
        keys = {
            { "<leader>ae", function() require("config.ai").ask() end, mode = { "n", "x" }, desc = "Ask / edit selection" },
            { "<leader>ai", function() require("config.ai").terminal("chat") end, desc = "Restricted AI chat" },
            { "<leader>aa", function() require("config.ai").terminal("chat") end, desc = "Alias for Space a i" },
            { "<leader>aw", function() require("config.ai").toggle_layout() end, desc = "Float / right split for AI chat" },
            { "<leader>ac", function() require("config.ai").terminal("agent") end, desc = "Toggle coding agent" },
            { "<leader>as", function() require("config.ai").choose() end, desc = "Switch AI provider" },
            { "<leader>ar", function() require("config.ai").review() end, desc = "Review project changes" },
        },
    },
}
