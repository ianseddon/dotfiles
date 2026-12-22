# Desktop shell

One Quickshell desktop shell for the desktop and the laptop, and one colour scheme that a single command switches. The shell should be minimal, look good, and stay out of the way until it is needed. The main [README](../../README.md#theme) covers setup and use. This page records what is built, what is planned, and the decisions behind it.

## Modules

| Module | Responsibility | Status |
|---|---|---|
| `theme` | The palette format, the `theme` command, templates and reload hooks. | Built |
| `app-themes` | Colours for the terminals, the terminal apps and nvim. | Built |
| `shell-core` | The Quickshell service, shared colours, fonts and sizes, and the theme preview. | Built |
| `bar` | Workspaces, clock, media, indicators, tray, system, volume, battery and power. | Built |
| `greeter` | The login screen on greetd. | Built. Each machine keeps its old login screen until you run `system/greetd/install`. |
| `lock` | The session locker, with Hyprlock as the fallback. | Built |
| `launcher` | Finds and starts apps. | Vicinae is on trial, and Rofi stays until the trial ends. If Vicinae doesn't fit, a Quickshell launcher replaces both. |
| `notifications` | Popups, history and do not disturb. Replaces swaync. | Planned |
| `osd` | A volume popup on change. | Planned |
| `power-menu` | Lock, log out, suspend, reboot and shut down. Replaces `hyprshutdown`. | Planned |
| `connectivity` | Themed VPN and Bluetooth panels. Replaces nm-applet and blueman in the tray. | Planned |
| `bar-info` | GitHub review requests, weather and updates in the bar. | Planned |

An old tool stays until its replacement is verified.

## Decisions

- **Own shell, not a prebuilt one.** Noctalia, DankMaterialShell and Caelestia are too large, and each brings its own look.
- **Omarchy's palette format, not its code.** The format is unchanged, so an Omarchy theme can be copied in and used as it is. Omarchy's implementation depends on the rest of Omarchy.
- **Switching never edits a tracked file.** `theme` renders to `~/.local/state/theme` and switches in one step, so a failed render changes nothing. It never runs `sudo`.
- **Terminal colours, not a synced theme.** Terminal apps use the terminal's 16 colours, so they follow the theme on the M75q too, with no files copied there. nvim needs more than 16 colours, so it loads the theme's own colour scheme and uses Kanagawa where no theme is set.
- **ANSI black is `darker_background`, not `background`.** Otherwise, text and bars drawn in black would be invisible.
- **Calm at rest.** The bar shows icons. Detail appears on hover or click, and a value shows by itself only while it is abnormal. There is no window title.
- **One source for style.** Colours and fonts come from `Theme`, and sizes come from `Style`. Data lives in `services/` and widgets live in `bar/`, so other modules can reuse the data.
- **Cheap polling.** Nothing polls faster than every 2 seconds, and a file read is preferred to starting a process.

## Deferred

- **Agent usage quota in the bar:** only if CLIProxyAPI can report it.
- **Wallpapers per theme.**
- **Light themes.**
- **Brightness of external monitors, over DDC/CI.**
