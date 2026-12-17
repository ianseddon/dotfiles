-- Minimal Hyprland configuration for running the Quickshell greeter on greetd.
-- Launch from /etc/greetd/config.toml:
--   command = "start-hyprland -- --config /etc/greetd/hyprland.lua"

hl.on("hyprland.start", function()
    hl.exec_cmd("sh -c 'THEME_PALETTE_PATH=/var/lib/greeter-theme/palette.json qs -p /etc/greetd/quickshell/greeter/shell.qml; hyprctl dispatch \"hl.dsp.exit()\"'")
end)

hl.monitor({
    output   = "",
    mode     = "preferred",
    position = "auto",
    scale    = "auto",
})

hl.config({
    general = {
        gaps_in     = 0,
        gaps_out    = 0,
        border_size = 0,
    },

    decoration = {
        rounding = 0,
        shadow   = { enabled = false },
        blur     = { enabled = false },
    },

    animations = {
        enabled = false,
    },

    misc = {
        disable_hyprland_logo           = true,
        disable_splash_rendering        = true,
        disable_hyprland_guiutils_check = true,
        disable_xdg_env_checks          = true,
        disable_watchdog_warning        = true,
        force_default_wallpaper         = 0,
    },

    ecosystem = {
        no_update_news  = true,
        no_donation_nag = true,
    },
})
