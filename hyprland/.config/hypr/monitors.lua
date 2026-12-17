------------------
---- MONITORS ----
------------------

-- See https://wiki.hypr.land/Configuring/Basics/Monitors/
-- > hyprctl monitors all
-- Machine-specific layouts live in hosts/<hostname>.lua.

-- Any other display: preferred mode, auto-placed, never rotated
hl.monitor({
    output   = "",
    mode     = "preferred",
    position = "auto",
    scale    = "auto",
})
