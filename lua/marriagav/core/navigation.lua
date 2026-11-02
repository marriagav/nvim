-- Seamless <C-hjkl> navigation across nvim splits and the surrounding multiplexer.
--   tmux: handled by vim-tmux-navigator (its default mappings).
--   rex:  rex owns <C-hjkl>. nvim keeps a tiny state file with the directions
--         it's at the edge of, plus its mode. rex reads it: not at the edge ->
--         forward the key (nvim moves); at the edge -> rex moves block / tab.
--         See ~/.config/rex/init.lua.

if os.getenv("TMUX") then
	return
end

-- Not in tmux: keep vim-tmux-navigator from mapping <C-hjkl>.
vim.g.tmux_navigator_no_mappings = 1

local dirs = { h = "left", j = "down", k = "up", l = "right" }

for key, dir in pairs(dirs) do
	vim.keymap.set("n", "<C-" .. key .. ">", "<C-w>" .. key, { desc = "Navigate " .. dir })
end

if not os.getenv("REX_SESSION") then
	return
end

-- Rex sees the foreground pid: since 0.12 that's the TUI client (our parent),
-- so write the file under both pids.
local files = {}
for _, pid in ipairs({ vim.fn.getpid(), vim.uv.os_getppid() }) do
	table.insert(files, "/tmp/nvim-rex-" .. pid .. ".state")
end

local last
local function write_state()
	local edges = ""
	local cur = vim.fn.winnr()
	for key in ("hjkl"):gmatch(".") do
		if vim.fn.winnr(key) == cur then
			edges = edges .. key
		end
	end
	local mode = vim.api.nvim_get_mode().mode == "n" and "n" or "o"
	local state = edges .. " " .. mode
	if state == last then
		return
	end
	last = state
	for _, path in ipairs(files) do
		local f = io.open(path, "w")
		if f then
			f:write(state)
			f:close()
		end
	end
end

local group = vim.api.nvim_create_augroup("RexNavigation", { clear = true })
vim.api.nvim_create_autocmd(
	{ "VimEnter", "WinEnter", "WinNew", "WinClosed", "WinResized", "VimResized", "TabEnter", "ModeChanged" },
	{
		group = group,
		-- scheduled so layout changes (e.g. WinClosed) have settled
		callback = function()
			vim.schedule(write_state)
		end,
	}
)
vim.api.nvim_create_autocmd("VimLeavePre", {
	group = group,
	callback = function()
		for _, path in ipairs(files) do
			os.remove(path)
		end
	end,
})
