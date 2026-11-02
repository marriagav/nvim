-- Seamless navigation between nvim splits, rex blocks, and rex tabs.
--   ctrl+hjkl: if nvim is focused and not at its edge (or not in normal mode),
--   forward the key to it. Otherwise focus the rex block in that direction;
--   at the rex edge, h/l switch tab.
-- nvim side: ~/.config/nvim/lua/marriagav/core/navigation.lua
--   (keeps /tmp/nvim-rex-<pid>.state = "<edges> <n|o>", e.g. "hk n")

local TERMINAL = "com.superlogical.terminal"
local KEYS = { left = "h", down = "j", up = "k", right = "l" }

-- Returns the foreground nvim pid of a block, or nil.
local function focused_vim(block_id)
  local p = rex.block.call(TERMINAL, "process", { block_id = block_id })
  local fg = p and p.foreground
  if fg and (fg.name or ""):match("^n?vim") then
    return fg.pid
  end
end

-- Should nvim handle this key itself?
local function vim_handles(pid, key)
  local f = io.open("/tmp/nvim-rex-" .. pid .. ".state", "r")
  if not f then
    return true -- no state (plain vim / other config): let it have the key
  end
  local edges, mode = (f:read("*a") or ""):match("^(%l*) (%l)")
  f:close()
  if mode ~= "n" then
    return true -- insert / cmdline / terminal: <C-h> etc. mean something there
  end
  return not (edges or ""):find(key, 1, true)
end

rex.action({
  name = "navigate",
  title = "Navigate (nvim, block, then tab)",
  args = { direction = "string" },
  run = function(ctx, args)
    local dir = args.direction
    local key = KEYS[dir]

    local pid = ctx.origin == "key" and focused_vim(ctx.block_id)
    if pid and vim_handles(pid, key) then
      rex.client.queue("pane.send_key", { key = "ctrl+" .. key })
      return { moved = "vim" }
    end

    local before = rex.session.view({})
    local after = rex.session.focus_direction({ direction = dir })
    if before and after and before.revision ~= after.revision then
      return { moved = "block" }
    end

    if dir == "left" then
      rex.client.queue("client.tab.previous")
      return { moved = "tab" }
    elseif dir == "right" then
      rex.client.queue("client.tab.next")
      return { moved = "tab" }
    end
    return { moved = "none" }
  end,
})

for dir, key in pairs(KEYS) do
  rex.bind("ctrl+" .. key, "navigate", { direction = dir })
end
