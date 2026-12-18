local utils = require('secrets.meta.utils')

return {
  {
    'nvim-treesitter/nvim-treesitter',
    -- It is dap_repl needs nvim-dap-repl-highlights to be setup before it can
    -- be installed.
    dependencies = { 'LiadOz/nvim-dap-repl-highlights' },

    lazy = false,
    -- The `main` branch is a full rewrite that requires nvim 0.12+ and the
    -- tree-sitter CLI. Highlight and indent are not enabled automatically
    -- anymore, see the FileType autocmd below.
    branch = 'main',
    config = function()
      utils.setup_proxy()

      -- This is needed to make the neotest-testrunner adapter work
      -- neotest uses Plenary's filetype function to define the filetype
      -- of a buffer based on their filename, which works in most cases
      -- but not for hack files.
      vim.treesitter.language.register('hack', 'php')

      -- This drasticaly improves the javascript code highlight especially on
      -- flow and jsx code.
      vim.treesitter.language.register('tsx', 'javascript')

      local ts = require('nvim-treesitter')
      ts.setup({
        install_dir = vim.fs.joinpath(vim.fn.stdpath('data'), 'site'),
      })
      -- Lets nvim-dap-repl-highlights register the dap_repl parser before we
      -- try to install it, otherwise it is skipped as an unsupported language.
      vim.api.nvim_exec_autocmds('User', { pattern = 'TSUpdate' })
      -- Async, and a no-op for the parsers that are already installed.
      ts.install({
        'javascript',
        'typescript',
        'tsx',
        'lua',
        'html',
        'fish',
        'json',
        'yaml',
        'scss',
        'css',
        'python',
        'bash',
        'erlang',
        'graphql',
        'hack',
        'vim',
        'regex',
        'markdown',
        'markdown_inline',
        'dap_repl',
        'query',
        'vimdoc',
        'kotlin',
        'toml',
        'ini',
      })

      vim.api.nvim_create_autocmd('FileType', {
        group = vim.api.nvim_create_augroup('treesitter_start', {}),
        callback = function(args)
          local lang = vim.treesitter.language.get_lang(args.match)
          if not lang then
            return
          end
          -- Fails when there is no parser installed for this language.
          if not pcall(vim.treesitter.start, args.buf, lang) then
            return
          end
          if vim.treesitter.query.get(lang, 'indents') then
            vim.bo[args.buf].indentexpr =
              "v:lua.require'nvim-treesitter'.indentexpr()"
          end
        end,
      })
    end,
    build = function()
      utils.setup_proxy()
      require('nvim-treesitter').update()
    end,
  },
  {
    'windwp/nvim-ts-autotag',
    dependencies = { 'nvim-treesitter/nvim-treesitter' },
    opts = {},
  },
  {
    'JoosepAlviste/nvim-ts-context-commentstring',
    dependencies = { 'nvim-treesitter/nvim-treesitter' },
    config = function()
      local config = require('ts_context_commentstring.config').config
      require('ts_context_commentstring').setup({
        enable_autocmd = false,
        languages = {
          hack = config.languages.php,
        },
      })
      local get_option = vim.filetype.get_option
      vim.filetype.get_option = function(filetype, option)
        return option == 'commentstring'
            and require('ts_context_commentstring.internal').calculate_commentstring()
          or get_option(filetype, option)
      end
    end,
  },
}
