-- Hyprland Lua config (hyprlang .conf is deprecated since 0.55).
-- https://wiki.hypr.land/Configuring/Start/
-- API stubs for editor completion: /usr/share/hypr/stubs/hl.meta.lua
--
-- Each require runs in its own scope: an error in one module does not stop the others.

require("envs")
require("monitors")
require("input")
require("bindings")
require("looknfeel")

-- Machine-specific GPU routing, monitors, SSH agent, and laptop keys live in
-- hosts/<hostname>.lua when present.
local f = io.open("/etc/hostname", "r")
local host = f and f:read("*l")
if f then
    f:close()
end
if host then
    host = host:match("^%s*(.-)%s*$")
    if host ~= "" then
        local ok, err = pcall(require, "hosts." .. host)
        if not ok and not tostring(err):match("module 'hosts%." .. host:gsub("%-", "%%-") .. "' not found") then
            error(err)
        end
    end
end

require("theme") -- after looknfeel and host overrides: the theme's colours win
require("autostart")
require("windows")
