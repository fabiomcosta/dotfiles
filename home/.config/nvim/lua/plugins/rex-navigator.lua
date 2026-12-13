-- vim-tmux-navigator only forwards to tmux. Under Rex ($TMUX unset), do the same
-- with Rex: move between nvim splits and, at the edge, move Rex focus.
-- Rex's ctrl+hjkl binding (home/.config/rex/init.lua) passes the keys through to nvim.
return {
  {
    'christoomey/vim-tmux-navigator',
    config = function()
      if vim.env.TMUX ~= nil or vim.env.REX_BLOCK == nil or vim.fn.executable('rex') ~= 1 then
        return
      end

      local directions = {
        Left = { wincmd = 'h', rex = 'left' },
        Down = { wincmd = 'j', rex = 'down' },
        Up = { wincmd = 'k', rex = 'up' },
        Right = { wincmd = 'l', rex = 'right' },
      }
      for name, dir in pairs(directions) do
        vim.api.nvim_create_user_command('TmuxNavigate' .. name, function()
          local win = vim.api.nvim_get_current_win()
          vim.cmd('wincmd ' .. dir.wincmd)
          if vim.api.nvim_get_current_win() ~= win then return end
          -- a block ID works as the session; no wrapping (the default)
          vim.system({
            'rex', 'api', 'call', '-s', vim.env.REX_BLOCK,
            'session.focus_direction', vim.json.encode({ direction = dir.rex }),
          })
        end, { force = true })
      end
    end,
  },
}
