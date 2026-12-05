-- Mason tools to install beyond what LazyVim core and the enabled extras (lazyvim.json) already provide.
-- `x-nvim-deps` installs this resolved list headless; interactive nvim installs it on first start.
-- LSP binaries for the Claude Code *-lsp plugins are not listed here: x-nvim-deps adds them from
-- the managed settings' enabledPlugins.
return {
  {
    "mason-org/mason.nvim",
    opts = {
      ensure_installed = {
        -- general shell tooling, independent of language extras
        "bash-language-server",
        "shellcheck",
      },
    },
  },
}
