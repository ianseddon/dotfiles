-- <C-h/j/k/l> move between nvim splits and, at an edge, into the neighbouring
-- Herdr pane. herdr-app's pane-nav mod (herdr-app/.config/herdr-app/mods/pane-nav)
-- sends these keys on to nvim, and at a split edge nvim asks the app to move
-- focus. herdr-app runs on the desktop only, so on other machines (the M75q's
-- terminals) the keys stay within nvim.
local herdr = (vim.env.HC_TERMINAL_ID or "") ~= "" and vim.fn.executable("herdr-app") == 1

local function nav(wincmd, dir)
	local prev = vim.api.nvim_get_current_win()
	vim.cmd("wincmd " .. wincmd)
	if herdr and vim.api.nvim_get_current_win() == prev then
		vim.system({ "herdr-app", "do", "pane.go", "--direction", dir })
	end
end

for lhs, args in pairs({
	["<C-h>"] = { "h", "left" },
	["<C-j>"] = { "j", "down" },
	["<C-k>"] = { "k", "up" },
	["<C-l>"] = { "l", "right" },
}) do
	vim.keymap.set("n", lhs, function()
		nav(args[1], args[2])
	end, { silent = true, desc = "Navigate " .. args[2] .. " (nvim/Herdr)" })
end
