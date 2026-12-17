----------------------------------------
---- HOST: arch-g14 (Zephyrus G14) -----
----------------------------------------

-- Local ssh-agent user service (~/.config/systemd/user/ssh-agent.service).
hl.env("SSH_AUTH_SOCK", os.getenv("XDG_RUNTIME_DIR") .. "/ssh-agent.socket")

-- Hybrid AMD/NVIDIA GPU routing:
-- eDP-1 and HDMI-A-1 are wired to the AMD Renoir iGPU. Pinning AQ_DRM_DEVICES to
-- the iGPU keeps the GTX 1660 Ti asleep in D3cold (~4 W saved) while NVIDIA
-- offload still works per-app. To drive a USB-C DisplayPort monitor on the
-- dGPU in Hybrid mode, append `:` .. cards_dir .. "arch-g14-dgpu".
local cards_dir = os.getenv("HOME") .. "/.config/hypr/cards/"
hl.env("AQ_DRM_DEVICES", cards_dir .. "arch-g14-igpu")

-- Performance on AC, power efficiency on battery:
-- - AC: 120 Hz, blur, and shadows enabled (asusd sets Performance profile).
-- - Battery: 60 Hz, blur and shadows disabled (asusd sets Quiet profile).
local function read_on_ac()
    local f = io.open("/sys/class/power_supply/AC0/online", "r")
    if not f then
        return true
    end
    local val = f:read("*l")
    f:close()
    return val ~= "0"
end

local last_ac = nil
local function sync_power_mode()
    local on_ac = read_on_ac()
    if on_ac == last_ac then
        return
    end
    last_ac = on_ac

    hl.monitor({
        output   = "eDP-1",
        mode     = on_ac and "1920x1080@120" or "1920x1080@60",
        position = "0x0",
        scale    = 1,
    })

    hl.config({
        decoration = {
            blur   = { enabled = on_ac },
            shadow = { enabled = on_ac },
        },
    })
end

sync_power_mode()
hl.timer(sync_power_mode, { timeout = 3000, type = "repeat" })

hl.config({
    input = {
        touchpad = {
            natural_scroll       = false,
            tap_to_click         = true,
            disable_while_typing = true,
        },
    },
})

-- Three-finger horizontal swipe switches workspaces.
hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })

-- Laptop hardware keys (locked = true so volume/brightness work on the lock screen).
local repeat_locked = { repeating = true, locked = true }

local function bind_key(keys, desc, cmd, opts)
    opts = opts or {}
    opts.description = desc
    hl.bind(keys, hl.dsp.exec_cmd(cmd), opts)
end

bind_key("XF86AudioRaiseVolume",  "Volume up",           "wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+", repeat_locked)
bind_key("XF86AudioLowerVolume",  "Volume down",         "wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-",      repeat_locked)
bind_key("XF86AudioMute",         "Mute output",         "wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle",     { locked = true })
bind_key("XF86AudioMicMute",      "Mute microphone",     "wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle",   { locked = true })
bind_key("XF86MonBrightnessUp",   "Brightness up",       "brightnessctl -q set 5%+",                       repeat_locked)
bind_key("XF86MonBrightnessDown", "Brightness down",     "brightnessctl -q set 5%-",                       repeat_locked)
bind_key("XF86KbdBrightnessUp",   "Keyboard brightness up",   "asusctl leds next",                         { locked = true })
bind_key("XF86KbdBrightnessDown", "Keyboard brightness down", "asusctl leds prev",                         { locked = true })
bind_key("XF86Launch4",           "Cycle ASUS fan/power profile", "asusctl profile next",                  { locked = true })
