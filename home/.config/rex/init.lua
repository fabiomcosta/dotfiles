-- Rex config, ported from ~/.tmux.conf. Reload with: rex config reload (or prefix + ctrl+r)
--
-- tmux prefix is C-a, so every `bind X` there is `ctrl+a>X` here.

local PREFIX = "ctrl+a"
local function p(keys) return PREFIX .. ">" .. keys end

-- Sending the prefix itself to the program (tmux `send-prefix`), e.g. readline's beginning-of-line
rex.bind(p("ctrl+a"), "pane.send_key", { key = "ctrl+a" })

----------------------------------------------------------------------
-- Splits / tabs (tmux windows) / panes
----------------------------------------------------------------------
rex.bind(p("shift+\\"), "pane.split", { direction = "right" }) -- |
rex.bind(p("-"), "pane.split", { direction = "down" })
rex.bind(p("c"), "client.tab.new")

-- tmux defaults that were still active in the old config
rex.bind(p("z"), "pane.zoom")
rex.bind(p("x"), "pane.close")
rex.bind(p("shift+7"), "client.tab.close") -- &
rex.bind(p(","), "client.tab.rename")
rex.bind(p("n"), "client.tab.next")
rex.bind(p("p"), "client.tab.previous")
rex.bind(p("s"), "session.switch")
for i = 1, 9 do
  rex.bind(p(tostring(i)), "client.tab.goto", { index = i }) -- base-index 1
end

-- move tabs left/right (tmux: swap-window -t -1 / +1)
rex.bind(p("i"), "client.tab.move.backward")
rex.bind(p("o"), "client.tab.move.forward")

-- vim-style pane selection
rex.bind(p("h"), "pane.focus", { direction = "left" })
rex.bind(p("j"), "pane.focus", { direction = "down" })
rex.bind(p("k"), "pane.focus", { direction = "up" })
rex.bind(p("l"), "pane.focus", { direction = "right" })

-- copy mode (mode-keys vi): prefix + [ ; v / y / h j k l / and / n inside it are Rex's defaults
rex.bind(p("["), "pane.copy_mode.enter")

rex.bind(p("ctrl+r"), "client.config.reload")

----------------------------------------------------------------------
-- Resizing (tmux `bind -r C-h/j/k/l`)
-- Rex has no repeat timer, so prefix + r enters a mode where ctrl+hjkl keep resizing
-- until enter/escape. (In tmux `r` was respawn-pane, which Rex has no counterpart for.)
----------------------------------------------------------------------
rex.mode("repeat", { exclusive = true })
rex.bind(p("r"), "client.mode.enter", { name = "repeat" })
rex.bind("repeat/enter", "client.mode.exit")
rex.bind("repeat/escape", "client.mode.exit")

for key, dir in pairs({ h = "left", j = "down", k = "up", l = "right" }) do
  rex.bind(p("ctrl+" .. key), "pane.resize", { direction = dir })
  rex.bind("repeat/ctrl+" .. key, "pane.resize", { direction = dir })
end

----------------------------------------------------------------------
-- vim-tmux-navigator: ctrl+h/j/k/l move between panes, except when vim/nvim/fzf is
-- in the foreground, where the key goes to the program instead.
-- (`ctrl+a l` for clear-screen is gone on purpose, as in the tmux config.)
----------------------------------------------------------------------
local PASSTHROUGH = { vim = true, nvim = true, vi = true, view = true, vimx = true,
                      gvim = true, lvim = true, fzf = true }

local function foreground_name(ctx)
  local proc = rex.block.call("com.superlogical.terminal", "process", { block_id = ctx.block_id })
  local fg = proc and proc.foreground
  return fg and fg.name or ""
end

for key, dir in pairs({ h = "left", j = "down", k = "up", l = "right" }) do
  rex.bind("ctrl+" .. key, function(ctx, ev)
    if PASSTHROUGH[foreground_name(ctx)] then
      return false -- not handled: Rex sends the key to the terminal
    end
    -- key handlers can't queue client actions, so call the server API directly
    local _, err = rex.session.focus_direction{ session_id = ctx.session_id, direction = dir }
    if err ~= nil then return false end
    return true
  end)
end

----------------------------------------------------------------------
-- extrakto: prefix + tab lists the words/paths/urls on screen (most recent first),
-- and types the chosen one into the pane.
----------------------------------------------------------------------
local EXTRAKTO_MIN_LENGTH = 5

local function extract_tokens(text)
  local lines = {}
  for line in (text .. "\n"):gmatch("(.-)\n") do lines[#lines + 1] = line end

  local seen, out = {}, {}
  for i = #lines, 1, -1 do
    local toks = {}
    for tok in lines[i]:gmatch("%S+") do toks[#toks + 1] = tok end
    for j = #toks, 1, -1 do
      local t = toks[j]
      t = (t:gsub("^[%(%[{<\"'`]+", ""))
      t = (t:gsub("[%)%]}>\"'`,;:%.]+$", ""))
      if #t >= EXTRAKTO_MIN_LENGTH and not seen[t] then
        seen[t] = true
        out[#out + 1] = { id = t, title = t }
        if #out >= 2000 then return out end
      end
    end
  end
  return out
end

rex.action{
  name = "extrakto",
  title = "Extrakto: Insert Text From Screen",
  description = "Pick a word, path or URL from the pane's screen and scrollback and type it into the pane",
  run = function(ctx, args)
    local terminal = "com.superlogical.terminal"
    local screen = rex.block.call(terminal, "format", {
      block_id = ctx.block_id, format = "text", trim = true, unwrap = true,
    })
    local items = extract_tokens(screen and screen.content or "")
    if #items == 0 then return end

    local choice = rex.ui.pick{ title = "Extrakto", items = items }
    if choice == nil then return end

    rex.block.call(terminal, "input", {
      block_id = ctx.block_id,
      parts = { { text = choice } },
    })
  end,
}
rex.bind(p("tab"), "extrakto")

----------------------------------------------------------------------
-- Reapply app settings (the Rex app keeps these itself, init.lua can't set them).
-- Run once on a new machine: shift+cmd+p -> "Apply My Settings"  (or: rex do apply_settings)
----------------------------------------------------------------------
local DRACULA = "/Applications/Ghostty.app/Contents/Resources/ghostty/themes/Dracula"

rex.action{
  name = "apply_settings",
  title = "Apply My Settings",
  description = "Dracula theme, JetBrainsMono 12, block cursor, smooth scrolling, compact panes",
  run = function(ctx, args)
    -- theme: only if the Ghostty theme file exists on this machine
    local f = io.open(DRACULA, "r")
    if f then
      f:close()
      rex.client.queue("client.theme.import", { path = DRACULA })
      rex.client.queue("client.setting.themes.dark.palette", { value = "Dracula" })
    end

    -- font and cursor (same as ghostty/config)
    rex.client.queue("client.setting.terminal.typography.font", { value = "JetBrainsMono Nerd Font Mono" })
    rex.client.queue("client.setting.terminal.typography.size", { value = 12 })
    rex.client.queue("client.setting.terminal.advanced_fonts.ligatures", { value = false })
    -- equivalent of ghostty's font-thicken: without it colors look less saturated than ghostty
    rex.client.queue("client.setting.terminal.advanced_fonts.smoothing", { value = true })
    rex.client.queue("client.setting.terminal.cursor.style", { value = "block" })
    rex.client.queue("client.setting.terminal.cursor.shaders", { value = true })
    rex.client.queue("client.setting.terminal.cursor.shader", { value = "warp" })

    -- scrolling and layout
    rex.client.queue("client.setting.terminal.scrolling.smooth", { value = true })
    rex.client.queue("client.setting.interface.panes.density", { value = "compact" })
    rex.client.queue("client.setting.interface.panes.headers", { value = "hidden" })
    -- left/right space around terminal text (6 looks right in full-screen programs like hunk)
    rex.client.queue("client.setting.interface.pane_padding.horizontal", { value = 6 })
    rex.client.queue("client.setting.interface.toolbar.auto_hide_toolbar", { value = "always_show" })

    -- MANUAL STEP (can't be set from here): Settings > Interface > Toolbar > Toolbar layout > Below.
    -- The toolbar.layout action only accepts above/left/right. With the toolbar below, the macOS
    -- window buttons (close/minimize/zoom) disappear from the tab row.
  end,
}
