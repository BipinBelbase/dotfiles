-- Adapted from LazyVim 999700997f72227187d49d8b92667183dc7fc809, Apache-2.0.
return {
  {},
  {},
  {
    "folke/snacks.nvim",
    priority = 1000,
    lazy = false,
    opts = {},
    config = function(_, opts)
      local notify = vim.notify
      require("snacks").setup(opts)
      require("snacks.dashboard").sections.startup = function(section)
        local stats = require("config.packages").stats()
        return {
          align = "center",
          text = {
            { (section.icon or "⚡ ") .. "Neovim loaded ", hl = "footer" },
            { stats.loaded .. "/" .. stats.count, hl = "special" },
            { " plugins in ", hl = "footer" },
            { ("%.2fms"):format(stats.startuptime), hl = "special" },
          },
        }
      end
      -- HACK: restore vim.notify after snacks setup and let noice.nvim take over
      -- this is needed to have early notifications show up in noice history
      if EditorConfig.has("noice.nvim") then
        vim.notify = notify
      end
    end,
  },
}
