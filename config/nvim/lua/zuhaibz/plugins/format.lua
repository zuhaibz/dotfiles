return {
  {
    "stevearc/conform.nvim",
    opts = function(_, opts)
      opts.formatters_by_ft.python = { "ruff_organize_imports", "ruff_format", stop_after_first = false }
    end,
  },
}
