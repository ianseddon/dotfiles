-------------------------
---- HOST: pc (desktop) ---
-------------------------

-- Proton Pass serves the SSH keys (proton-pass/, vault "SSH").
hl.env("SSH_AUTH_SOCK", os.getenv("XDG_RUNTIME_DIR") .. "/proton-pass-agent.sock")

-- From https://wiki.hypr.land/Nvidia/
hl.env("LIBVA_DRIVER_NAME", "nvidia")
hl.env("GBM_BACKEND", "nvidia-drm")
hl.env("__GLX_VENDOR_LIBRARY_NAME", "nvidia")

-- From https://wiki.hypr.land/Configuring/Advanced-and-Cool/Multi-GPU/
-- Pin the NVIDIA card as the only GPU. AQ_DRM_DEVICES is colon-separated and
-- the stable /dev/dri/by-path name contains colons, so cards/pc links to it.
hl.env("AQ_DRM_DEVICES", os.getenv("HOME") .. "/.config/hypr/cards/pc")

hl.env("GDK_SCALE", "1.75")

-- Match by make/model/serial, not connector: DP-1/DP-2 swap between the screens.
-- Left monitor, horizontal: the main screen.
local main = "desc:LG Electronics LG HDR 4K 0x00052A41"
hl.monitor({
    output   = main,
    mode     = "highres",
    position = "0x0",
    scale    = 1.25,
})

-- Start each session on the main screen. Without this, the vertical screen
-- comes first and gets workspace 1 and the cursor, and focus follows the cursor.
-- The vertical screen skips workspace 1 because it is bound here, and takes 2.
hl.workspace_rule({ workspace = "1", monitor = main, default = true })

hl.config({
    cursor = {
        no_hardware_cursors = true,
        -- Warps the cursor to the middle of the main screen at startup and focuses it.
        default_monitor     = main,
    },
})

-- Right monitor, rotated 270 deg
hl.monitor({
    output    = "desc:Acer Technologies V277U TDCAA002852A",
    mode      = "highres",
    position  = "3072x-450",
    scale     = 1,
    transform = 3,
})
