# Dotfiles

Dotfiles for three Arch machines, deployed with [GNU Stow](https://www.gnu.org/software/stow/):

- **Desktop:** the Hyprland workstation. `XDG_CONFIG_HOME` is set (uwsm).
- **Laptop:** the Arch laptop (ROG Zephyrus G14). Runs the same Hyprland, Quickshell, and CLI setup with host-specific GPU, monitor, and laptop key overrides (`hyprland/.config/hypr/hosts/arch-g14.lua`). Arch keeps the system Docker daemon, ASUS/hardware tooling, desktop session, and GUI apps.
- **M75q:** the headless development host on the tailnet, reached over Tailscale SSH and Herdr. `XDG_CONFIG_HOME` is unset. It is a tagged Tailscale node (`tag:server`), so it has no personal owner: the tailnet policy has to let your devices reach `tag:server`.

All three run the same development tools from one Nix flake and the same agent, review, and shell config from the Stow packages here. What only one machine needs is in its own place: `nix/hosts/<name>.nix` for packages, the `m75q` package for the M75q's units.

## Structure

Each top-level directory is a Stow package, mirroring `$HOME`.

| Package | What it holds | Desktop | Laptop | M75q |
|---|---|---|---|---|
| `nix` | The flake and its fish/session PATH integration | ✓ | ✓ | ✓ |
| `m75q` | Rootless Docker, the legacy herdr TUI's server unit (see [Herdr](#herdr)), `DOCKER_HOST`, the T3 server's settings and environment (see [T3 Code server](#t3-code-server-m75q)) | | | ✓ |
| `fish` | Shell config and functions; the Tide prompt's settings (`conf.d/tide.fish`) | ✓ | ✓ | ✓ |
| `atuin`, `direnv` | Shell history search; per-directory environments (nix-direnv) | ✓ | ✓ | ✓ |
| `git`, `gh`, `gh-dash`, `lazygit`, `bat`, `fd`, `nvim` | CLI tool config | ✓ | ✓ | ✓ |
| `agents` | `~/AGENTS.md` and shared skills | ✓ | ✓ | ✓ |
| `pi`, `claude`, `codex`, `antigravity` | pi, Claude Code, Codex and Antigravity CLI configuration | ✓ | ✓ | ✓ |
| `worktrunk`, `hunk`, `tuicr` | Worktrees and review | ✓ | ✓ | ✓ |
| `herdr-app` | The Herdr app's work-board layout, its mods, and keys (see [Herdr](#herdr)) | ✓ | ✓ | |
| `herdr-core` | Agent templates for `hc run` (`pr-fix` and `pr-modernize`, which the work board dispatches, and the PR panel's `pr-review` and `pr-conflicts`) | ✓ | ✓ | ✓ |
| `herdr` | The retired herdr TUI's config and plugins, kept for firstmate (see [Herdr](#herdr)) | | | ✓ |
| `hyprland`, `rofi`, `ghostty`, `voxtype`, `fontconfig` | The desktop session (`hyprland/.config/hypr/hosts/<hostname>.lua` holds per-machine GPU, display, and laptop overrides) | ✓ | ✓ | |
| `theme` | The `theme` command: colour themes and fonts (see [Theme](#theme)) | ✓ | ✓ | |
| `quickshell` | The desktop shell, greetd greeter and session locker (see [Shell](#shell)) | ✓ | ✓ | |
| `vicinae` | The launcher on trial (see [Launcher](#launcher)) | ✓ | ✓ | |
| `proton-pass` | SSH agent serving keys from Proton Pass | ✓ | | |
| `borgmatic` | Hourly backups of `~` to BorgBase (see [Backups](#backups)) | ✓ | | |
| `commitizen` | Commit message conventions | ✓ | ✓ | ✓ |

`system/` (`greetd`, `pam`, and `pacman`) holds system files installed into `/etc` rather than stowed. `skills` isn't a Stow package either: it holds my own agent skills (see [Agents](#agents)), and `docs` holds the [desktop shell's design](docs/desktop-shell/README.md), the [PR review workflow](docs/pr-review.md) and the [M75q's installation guide](docs/m75q-arch-install.md).

Packages whose app writes its own state next to the config are stowed with `--no-folding`, so only the tracked files are links and the directory stays real. `agents` and `gh` are stowed without it: their directories are links on purpose.

fish's universal variables (`~/.config/fish/fish_variables`) stay out of the repository: Tide and sponge rewrite them all the time. Settings belong in `conf.d` as globals instead. Fish plugins (Tide, fzf.fish, done, sponge) come from Nix's `fishPlugins`, not fisher.

## Nix

`nix/` provides the development tools as a user profile on `x86_64-linux`. It is not an Arch installer or a NixOS configuration.

- **Arch owns:** the kernel, hardware, networking, the Nix daemon, OpenSSH, Tailscale, the desktop session, and the login shell (`/bin/fish` from pacman, so a login never depends on a Nix generation).
- **Nix owns:** every development tool, listed in `nix/dev.nix`: git and gh (with its extensions), worktrunk, Hunk, tuicr, the agents (pi, Claude Code, codex, Antigravity CLI), Node 24 with npm and Corepack, Bun, uv, mise, the AWS CLI, OpenTofu and SOPS for the homelab, linters, and the rest. `nix/hosts/m75q.nix` adds rootless Docker, herdr-core, and the legacy herdr TUI.
- **Stow owns:** the dotfile symlinks. No Home Manager.

A tool belongs in `dev.nix` when every machine uses it. uv manages Python interpreters and tools. In interactive Fish, mise defaults to Node 24 and reads project versions from `.node-version`, `.nvmrc` and `.tool-versions`. For projects that specify only `engines.node`, mise uses the default. Scripts and services get Node 24 from Nix.

nixpkgs is the only flake input that moves on its own, so `nix flake update` advances everything. pi is the exception: it comes from its repository at a release tag (`inputs.pi.url` in `flake.nix`), because nixpkgs trails its releases and its main branch often doesn't build.

### Bootstrap a machine

From an installed, networked Arch system with a normal sudo user:

```bash
sudo pacman -Syu --needed nix git fish openssh tailscale stow
sudo systemctl enable --now nix-daemon.service tailscaled.service
source /etc/profile.d/nix-daemon.sh
sudo tailscale up --ssh

git clone https://github.com/ianseddon/dotfiles.git ~/dotfiles
cd ~/dotfiles
# `desktop`, `laptop`, or `m75q`. Explicit flags: the user-level nix.conf isn't stowed yet.
nix --extra-experimental-features 'nix-command flakes' profile add path:.#m75q
export PATH="$HOME/.nix-profile/bin:$PATH"

# pi's settings.json: drop the state pi writes back on each machine when staging.
git config filter.pi-settings.clean "jq --indent 2 'del(.deviceId, .lastChangelogVersion, .extensionChangelogVersions)'"
git config filter.pi-settings.smudge cat

mkdir -p ~/.config/{worktrunk,herdr-core,hunk,pi} ~/.pi/agent ~/.claude ~/.gemini/{antigravity-cli,config}
stow --no-folding --target="$HOME" nix fish atuin direnv git gh-dash lazygit bat fd nvim pi claude codex antigravity herdr-core worktrunk hunk
stow --target="$HOME" agents gh tuicr
mise install node
```

The M75q also stows `m75q` and, while firstmate needs the herdr TUI, `herdr` (both `--no-folding`, after `mkdir -p ~/.config/herdr`). It starts its user services; lingering runs them without a login:

```bash
sudo loginctl enable-linger "$USER"
systemctl --user daemon-reload
systemctl --user enable --now docker.service herdr.service
```

Keep the checkout at `~/dotfiles`: the symlinks and the profile refer to it. Stow refuses to overwrite existing files; move each aside and compare it with the repo's version rather than forcing it.

Then sign in: `gh auth login`, `claude`, `codex login`, `agy`, and pi's `/login` per provider. Nothing in this repository holds a credential (see [Secrets](#secrets)).

### Update and roll back

```bash
cd ~/dotfiles
nix flake update --flake path:.          # nixpkgs; a pi release is an edit of its tag
nix build --no-link path:.#desktop path:.#laptop path:.#m75q
nix profile upgrade desktop               # or laptop, m75q
# Review and commit flake.lock.

nix profile history
nix profile rollback
```

On the M75q, a new herdr-core takes over at the next `hc server restart`, which keeps its terminals running. The legacy herdr TUI keeps running its old binary, and its panes, until its server stops.

### Docker (M75q)

Docker runs rootless: `docker.service` is a `systemd --user` unit running the profile's `dockerd-rootless`, so there's no pacman Docker, `docker` group, or sudo. Arch only supplies `newuidmap`/`newgidmap` and the `ian:100000:65536` range in `/etc/subuid` and `/etc/subgid`. `m75q/.config/fish/conf.d/docker.fish` points the CLI at `/run/user/$UID/docker.sock`, because Tailscale SSH sessions don't set `XDG_RUNTIME_DIR`.

```bash
systemctl --user status docker.service
docker info --format '{{json .SecurityOptions}}'   # includes "name=rootless"
```

Rootless limits: published ports must be 1024 or higher, `--network host` is RootlessKit's namespace, and files that non-root container users write to bind mounts belong to subordinate UIDs (reclaim with `docker run --rm -v "$PWD:/w" alpine chown -R 0:0 /w`). Images and volumes live under `~/.local/share/docker`.

## Theme

One command sets the desktop's colour scheme, and another sets its fonts. The two are independent. The design is in [docs/desktop-shell/](docs/desktop-shell/).

```bash
theme list                          # the current theme is marked
theme set tokyo-night               # or choose Set Theme in Vicinae
theme font                          # the mono and sans families in use
theme font mono "JetBrains Mono"    # any installed family (fc-list : family)
theme check                         # validate every theme without switching
```

**Colours.** A theme is a folder in `theme/.config/theme/themes/<name>/`, holding a `colors.toml` in [Omarchy's palette format](https://github.com/basecamp/omarchy/blob/master/docs/theming.md).

- The [Omarchy collection](https://github.com/omacom/omarchy/tree/94e09f0f6a71cba0e4b9137696afcdb798de67b7/themes) supplies [MIT-licensed](docs/desktop-shell/LICENSE.omarchy) palettes for Catppuccin, Everforest and Nord. Kanagawa and Tokyo Night keep their local colours and native Neovim ports. To add another theme, copy just its `colors.toml` into a new theme folder and run `theme check`.
- **Theme files:** other files in a theme folder replace the generated file of the same name. This is how a theme uses an app's native port.
- **Templates:** each target app has a template in `templates/`, with placeholders like `{{ accent }}`, `{{ accent_strip }}` (no `#`) and `{{ accent_rgb }}`.
- **Generated files:** `theme set` writes them to `~/.local/state/theme/current/`, and the app configs include them from there. Switching therefore never changes a tracked file.

**T3 Code.** After opening T3 Code for the first time, run `theme set "$(theme current)"` and select **Dotfiles** in T3 Code with appearance set to **System**. The `32-t3-code` hook updates `~/.t3/userdata/themes/dotfiles.json` on each switch.

**Fonts.** `theme font` writes `~/.local/state/theme/fonts.conf`, which `fontconfig/fonts.conf` includes ahead of its defaults (Mononoki Nerd Font, Inter). Delete that file to return to the defaults.

- **One source:** fontconfig's `monospace` and `sans-serif` aliases decide the fonts. Apps should ask for those generic names, not a named font.
- **Icons:** `Symbols Nerd Font` supplies icons to fonts that have none.
- **Packages:** the fonts come from pacman (Desktop and Laptop):

  ```bash
  # Defaults, icons, and coverage: Latin, emoji, Japanese, Chinese, Korean, and
  # Arial/Times/Courier-compatible metrics for web pages.
  sudo pacman -S --needed inter-font ttf-mononoki-nerd ttf-nerd-fonts-symbols \
      noto-fonts noto-fonts-emoji noto-fonts-cjk ttf-liberation
  # Monospace alternatives for `theme font mono`.
  sudo pacman -S --needed ttf-jetbrains-mono-nerd ttf-firacode-nerd ttf-ibmplex-mono-nerd
  ```

  Arch's default presets already turn on antialiasing, slight hinting and the LCD filter. Subpixel rendering stays off: DP-3 is rotated, so its subpixels run vertically, and translucent windows would give the text colour fringes.

**Reload hooks.** After either command, the hooks in `hooks/` bring each app in line:

| Hook | What it updates |
|---|---|
| Hyprland | Its borders, via `hyprctl reload`. |
| Quickshell | It re-reads the palette and the fonts. |
| nvim | Running instances load the theme's colour scheme. |
| Vicinae, T3 Code | Their generated `dotfiles` theme. |
| GTK and libadwaita | gsettings points at the generic font names, and its light or dark mode follows the theme. |
| herdr-app | Its theme (`themes/current.json`) and its fonts (`settings.json`). It does not read fontconfig's aliases, so the hook gives it the resolved family names. |
| Ghostty | It reloads on `SIGUSR2`. |
| The login screen | It gets a copy of the palette. |

hyprlock reads its colours each time it starts. Terminal apps (fish, the Tide prompt, fzf, bat, delta, gh-dash, tuicr, Hunk, pi and Claude Code) use the terminal's 16 colours, so they follow the theme on the M75q too. Hunk and pi read the colours when they start, so restart them after a switch.

The login screen runs as the `greeter` user, which can't read `~`, so `system/greetd/install` copies the Quickshell greeter to `/etc/greetd/quickshell` and sets up `/var/lib/greeter-theme` (where the greeter hook copies the active palette):

```bash
sudo ./system/greetd/install
theme set "$(theme current)"
```

**City Lights** shares `greeter/AuthView.qml` across three Quickshell entry points. `greeter/shell.qml` runs under greetd and launches Hyprland through UWSM. [qylock](https://github.com/Darkkal44/qylock) loads `Main.qml` and supplies the session account and authentication backend. To make the theme available in a local qylock checkout, link the whole directory so its artwork and shared palette stay together.

```bash
# From the qylock checkout, with quickshell stowed
ln -s "$HOME/.config/quickshell/greeter" themes/city-lights
```

This only registers the theme. Hypridle uses the locker selected by `lock_cmd` in `hypridle.conf`. The qylock adapter was tested with [4bf1400](https://github.com/Darkkal44/qylock/tree/4bf1400a0383695fb6d3e12b28c35f996a3db9a4) on Wayland.

Hypridle starts `quickshell-lock.service` on idle and before suspend. The service runs independently of the launcher and falls back to Hyprlock if Quickshell fails to start. Hypridle waits for Hyprland to confirm the lock before sleep. To lock immediately, run `loginctl lock-session`.

After stowing `quickshell` and `hyprland`, run `systemctl --user daemon-reload` and `systemctl --user restart hypridle` to pick up changes. Leave the lock service disabled at login. Hypridle starts it on demand.

The locker uses the Wayland session lock protocol and the existing `/etc/pam.d/hyprlock` policy for the current user. Each display gets a single desktop snapshot blurred in memory with `grim` and ImageMagick. If capture fails or takes longer than 350 ms, the theme background takes its place.

Run `quickshell/tests/lock-smoke` to test password rejection, clearing and retry in a private headless Sway session with a temporary PAM policy. It requires Sway, wtype, Python 3 and pam_exec.

Tests and lint, from the repo root:

```bash
python3 -m unittest discover -s theme/tests
(cd theme && ruff check . && ruff format --check . && basedpyright)
shellcheck theme/.config/theme/hooks/*
```

## Shell

The desktop shell is [Quickshell](https://quickshell.org/). The design is in [docs/desktop-shell/](docs/desktop-shell/). It is the bar, the login screen and the session locker, plus the shared theme and style values and a theme preview. The bar is calm at rest and shows detail on hover or click; values and indicators appear by themselves only when something needs attention.

```bash
sudo pacman -S --needed quickshell grim imagemagick   # the last two blur the lock screen
stow --target="$HOME" quickshell             # folded: ~/.config/quickshell links to the package
systemctl --user enable --now quickshell     # starts with the Hyprland session
qs ipc call theme preview                    # show or hide the palette and fonts
journalctl --user -u quickshell -f           # the log
qs -p ~/dotfiles/quickshell/.config/quickshell   # a second instance for development
```

Editing a QML file reloads the running shell. The `60-quickshell` theme hook tells every running instance to re-read the palette and fonts.

- **Colours and fonts:** `theme/Theme.qml` exposes the palette and the font families fontconfig resolves. It uses the resolved names rather than `monospace`, because Qt reads fontconfig's configuration only at startup, and exact names switch live.
- **Sizes:** spacing, radius, font sizes and motion are in `theme/Style.qml`.

Checks, from the repo root:

```bash
QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input quickshell/tests
/usr/lib/qt6/bin/qmllint -I /usr/lib/qt6/qml $(find "$PWD/quickshell/.config/quickshell" -name '*.qml')
/usr/lib/qt6/bin/qmlformat -i <file.qml>
```

Known noise:

- **`qmllint`'s path handling:** pass absolute paths. With relative paths it misreads `theme/qmldir` and reports the singletons as undeclared.
- **Quickshell's own type information (`qmllint`):** three kinds of finding come from it, and the code works in each case:
  - `PanelWindow` "is not creatable": Quickshell creates its window types through a proxy, so its type information marks them uncreatable.
  - `values` "not found on type UntypedObjectModel": Quickshell's object models have a `values` list that its type information doesn't describe.
  - A popup's `anchor.item`, `anchor.edges` and the like "not found": the same proxy problem, for `PopupWindow`.
- **`qt.qpa.wayland.textinput` "Trying to disable … but 0x0 is focused" (the log):** Qt logs this whenever a shell surface that had keyboard focus closes. It is a known, harmless Qt Wayland bug that also appears in other Qt apps and Quickshell shells.

## Launcher

[Vicinae](https://vicinae.com) is on trial as the launcher (`SUPER+SPACE`; Rofi remains on `SUPER+ALT+SPACE` until the trial ends). It comes from the AUR (`vicinae-bin`) and runs as its own user service, which launches apps through `uwsm app`.

```bash
sudo install -Dm 0644 system/pacman/hooks/vicinae-no-capability.hook /etc/pacman.d/hooks/vicinae-no-capability.hook   # before installing
paru -S vicinae-bin
stow --no-folding --target="$HOME" vicinae
printf '{\n\t"imports": ["dotfiles.jsonc"]\n}\n' > ~/.config/vicinae/settings.json   # if it doesn't exist yet
systemctl --user daemon-reload
systemctl --user enable --now vicinae vicinae-theme.path
theme set "$(theme current)"
```

- **Settings:** Vicinae rewrites `settings.json` itself, so the tracked settings live in `dotfiles.jsonc`, which `settings.json` imports and Vicinae never touches. They select the `dotfiles` theme and the system UI font.
- **Theme switching** — Open **Set Theme** to choose a desktop palette. The script replaces Vicinae’s built-in command in search and reads `theme list` each time. Selecting a palette runs `theme set`. The `35-vicinae` hook keeps Vicinae in sync, and the user path unit handles changes made directly to Vicinae’s saved theme.
- **Capability:** the package gives its input helper `cap_dac_override`, which lets it bypass every file permission. This user is in the `input` group, which is all the helper needs, so the pacman hook removes the capability after every install and upgrade.

## Dictation

[Voxtype](https://voxtype.io) types what you say into the focused window. `Alt+Space` starts and stops it, or hold Right Alt while you speak. The bar shows a microphone while it records or transcribes. Transcription runs locally on the CPU with NVIDIA's Parakeet model, which needs Voxtype's ONNX build. Use the AVX2 variant, because neither machine's CPU supports AVX-512.

```bash
VOXTYPE_VARIANTS=onnx-avx2 paru -S --rebuild voxtype-bin
sudo pacman -S --needed wtype
stow --no-folding --target="$HOME" voxtype
sudo voxtype setup onnx --enable
voxtype setup --download --model parakeet-tdt-0.6b-v3-int8 --no-post-install
voxtype setup systemd      # installs the user service
voxtype setup check
```

If it types nothing, run `voxtype setup check`, then read `journalctl --user -u voxtype -f`.

## Backups

The desktop backs up `~` to [BorgBase](https://www.borgbase.com) every hour with borgmatic, as a `systemd --user` timer. The `borgmatic` package holds the configuration and units, and `nix/hosts/desktop.nix` provides borgmatic and borg. The repository is `desktop` (`ssh://w0dtrp32@w0dtrp32.repo.borgbase.com/./repo`), encrypted with `repokey-blake2`; its server host keys are pinned in `borgmatic/.config/borgmatic/known_hosts`.

- **What's included:** all of `~` except what can be rebuilt or downloaded again: caches, package stores and toolchains, editor plugins, project dependencies and build output, apps whose state lives on their servers, `~/Downloads`, and database dumps. The list is `exclude_patterns` in `config.yaml`. To skip one directory without editing it, create a `.nobackup` file in it.
- **Git repositories** are backed up with their `.git`. Stashes, unpushed branches, uncommitted changes, and ignored `.env` files exist only on this disk, so a remote is not a backup of them. After a restore, reinstall dependencies (`pnpm install`, `uv sync`).
- **Retention:** 24 hourly, 7 daily, 4 weekly, and 12 monthly `home-*` archives.
- **Root-only material** goes into `system-*` archives with `backup-system`, which asks for authorisation through polkit: `/etc` (including `/etc/kernel/keys`), `/var/lib/sbctl`, and `/root/recovery` (a LUKS header backup it refreshes on each run, plus the factory Secure Boot keys). It isn't on the timer. Run it after changing `/etc`, the Secure Boot keys, or the LUKS key slots, such as a TPM re-enrollment.

Two things on each machine stay out of this repository:

- `~/.config/borgmatic/passphrase` (mode 0600). It and the exported repository key are also in Proton Pass, in the note **BorgBase desktop repository**.
- `~/.ssh/borgbase-desktop`, the BorgBase key with append-only access. A compromised desktop can add archives but not destroy old ones. Pruning only marks archives as deleted; to free space, use **More > Compact repo** in BorgBase.

BorgBase alerts by email when no backup has arrived for two days. The timer only runs while you're logged in (no lingering) and catches up on the next login. A failed run shows a desktop notification.

Setting up a machine, after adding its key to BorgBase:

```bash
ssh-keygen -t ed25519 -N '' -C desktop-backup@borgbase -f ~/.ssh/borgbase-desktop
stow --no-folding --target="$HOME" borgmatic
# Write the passphrase from Proton Pass to ~/.config/borgmatic/passphrase (mode 0600).
systemctl --user daemon-reload
systemctl --user enable --now borgmatic.timer
```

Restoring:

```bash
borgmatic list                                   # home-* archives
borgmatic mount --archive latest --mount-point ~/mnt/backup
borgmatic extract --archive latest --path home/ian/dev/some-repo --destination /tmp/restore
borgmatic -c ~/.config/borgmatic/system.yaml list   # system-* archives
```

## Agents

pi, Claude Code, codex, and Antigravity CLI (`agy`) all run from the Nix profile; their self-updaters don't apply.

- **Instructions:** `~/AGENTS.md` (from `agents/AGENTS.md`). Only pi reads it there. The `claude`, `codex` and `antigravity` packages link it to where each tool looks: `~/.claude/CLAUDE.md`, `~/.codex/AGENTS.md` and `~/.gemini/AGENTS.md`.
- **Skills:** `~/.agents/skills` is `agents/.agents/skills`, the shared set. Terminal review skills live in `~/.agents/pi-skills`, which only pi loads. My own skills (preferences and workflows) are written in `skills/` and linked in from there (`ian-reviewer -> ../../../skills/ian-reviewer`), so edits take effect immediately. Elsewhere, `pnpx skills add ianseddon/dotfiles` installs them, and only them: the CLI stops at `skills/` and never reaches the third-party copies. Skills a Nix package ships (Hunk, worktrunk, gh-stack) are links into `~/.nix-profile/share/skills`, so they move with the package. The other third-party skills are copies, and `agents/.agents/.skill-lock.json` records where they came from.
- **pi:** `pi/.pi/agent/settings.json` holds the shared settings and packages (`pi update --extensions` installs them). `pi-web-access` reads `web-search.json` from `~/.config/pi` when `XDG_CONFIG_HOME` is set and from `~/.pi/agent` when it isn't, so the file is linked into both. It routes `web_search` through Kagi (v1 API, funded balance), then keyless Exa, and reads `$KAGI_API_KEY` from the environment. The default provider is `cpa`, the self-hosted [CLIProxyAPI](https://cliproxyapi.ians.cloud) (`@hank-warren/pi-cliproxyapi-provider`, configured in `pi-cliproxyapi-provider/config.json`); `extensions/cliproxyapi-kimi.ts` adapts Kimi's message roles to it. Project-local `.pi` files are trusted without asking (`defaultProjectTrust: "always"`), so new worktrees don't stop firstmate workers at a trust prompt; install telemetry is off; and `pi update` refuses to self-update, pointing at the pinned tag in `flake.nix` instead. `@nicknisi/pi-session-name` names each session from its first prompt (`configs/session-name.json`), `keybindings.json` adds alt+m for the model picker because Herdr's pane navigation takes ctrl+l, and `PI_CLIPBOARD_OSC52` (in `fish/.config/fish/conf.d/pi.fish`) also sends pi's copies as OSC 52, so a session shown in another machine's Herdr window reaches that machine's clipboard.
- **Claude Code:** `claude/.claude/settings.json`, including the plugin marketplaces it installs from. It talks to CLIProxyAPI (`ANTHROPIC_BASE_URL`), and its `apiKeyHelper` reads the local encrypted key (see [Secrets](#secrets)). Auto memory is off (`autoMemoryEnabled: false`), so durable notes belong in this repository or a project's `AGENTS.md`, not in `~/.claude/projects/*/memory`. It doesn't read `~/.agents/skills`, so link each shared skill it should have in `claude/.claude/skills` and re-stow.
- **Antigravity CLI:** `keybindings.json` and `~/.gemini/config/skills.json` are tracked. `settings.json` is not, because agy rewrites it at startup. agy reads personal instructions from `~/.gemini/AGENTS.md`, not `~/AGENTS.md`, so the package links one to the other. `skills.json` loads pstack (see [pstack](#pstack)); agy finds the skills in `~/.agents/skills` on its own. `keybindings.json` moves the subagent approval keys off Herdr's pane and space navigation: alt+y approves the pending action (default ctrl+k) and alt+n jumps to the next subagent waiting for approval (default alt+j).
- **codex:** its `config.toml` is machine state (project trust, hook hashes), so it isn't tracked; add its plugins with `codex plugin add`.

### Checkouts and worktrees

Each repository has one clone, where [ghq](https://github.com/x-motemen/ghq) puts it: `~/src/<host>/<owner>/<repo>` (`ghq.root` in `git/.gitconfig`). `ghq get owner/repo` clones a new one, and `ghq list` lists them. gh-dash, the PR panel and the work board look for a clone there and clone it there when it's missing. Every other checkout is a worktrunk worktree, at `~/.worktrees/<repo>/<branch>` (the `worktree-path` in `worktrunk/.config/worktrunk/config.toml`), so each one gets the repository's hooks. firstmate keeps its own clones under its home; its worktrees follow the same `worktree-path`. `~/AGENTS.md` tells agents to use `wt` for every checkout, other people's PRs included (`wt switch pr:<N>`). The tools that create worktrees themselves go through it too:

- **Claude Code:** worktrunk's plugin (declared in its settings; on a new machine, `claude plugin install worktrunk@worktrunk`) routes its `WorktreeCreate` and `WorktreeRemove` hooks through `wt`.
- **pi-subagents:** `pi/.pi/agent/extensions/subagent/config.json` sets `worktreeProvider` to `worktrunk`, so managed worktrees fail rather than fall back to plain Git.
- **pi:** pi has no worktree hooks, so it runs `wt` directly. worktrunk's pi extension marks each worktree pi is working (🤖) or waiting (💬) in, for `wt list`. `nix/dev.nix` generates it with the installed worktrunk, so it moves with the package, and the `pi` package links it into `~/.pi/agent/extensions`.
- **Herdr:** the work board and gh-dash's checkout run `wt switch`, and Herdr's own New, Open and Remove worktree run worktrunk through forked mods (see [Herdr](#herdr)).
- **firstmate:** each home's `config/worktree-provider` is `worktrunk`.
- **T3 Code (M75q):** T3 cannot call `wt`. It runs `git worktree add` itself, in `~/.worktrees/<repo>`, and then runs worktrunk's start hooks. The folder names differ (see [T3 Code server](#t3-code-server-m75q)).

### pstack

In T3 Code use Codex for GPT, Claude Code for Claude and Antigravity for Gemini. Keep **Show skills in slash menu** on. Try a new thread with each provider before disabling pi in T3's provider settings. Terminal pi is independent.

| Harness | Start [pstack](https://github.com/cursor/plugins/tree/main/pstack) | Source |
|---|---|---|
| Codex | `$poteto-mode` | `~/.codex/skills/pstack` links to the pinned skills. |
| Claude Code | `/pstack:poteto-mode` | Upstream plugin. Register the marketplace and install the plugin after stowing (see below). |
| Antigravity | `/poteto-mode` | T3 uses a separate profile, so `skills.json` needs an absolute path. Change it if your home is not `/home/ian`. Antigravity keeps its own `/swarm`. |
| Terminal pi | `/skill:poteto-mode` | pi loads the pinned skills and both agents through `settings.json`. |

On a new machine, Claude's plugin CLI needs the marketplace registered even when `settings.json` already lists it:

```bash
claude plugin marketplace add cursor/plugins --sparse .claude-plugin harness/pstack/claude-code
claude plugin install pstack@cursor-plugins
```

In T3, `~/.agents/pstack/t3.md` maps pstack's tools to T3 and `t3-models.md` selects models for delegated tasks, not the parent thread. Claude loads the pointer through `~/.claude/rules/pstack.md`. These are instructions, not enforced provider restrictions. To check them, ask each harness to list its pstack implementation and review targets without launching workers. In standalone Antigravity, `antigravity.md` uses the session model for every seat. Terminal pi uses `pi.md` and `models.md`.

`pstack-pi` regenerates `agents/.agents/pstack/upstream/` from the Claude Code tree at the commit in `agents/.agents/pstack/commit`. It checks all three adapters, replaces the harness pointers, converts the two agent definitions for pi-subagents and leaves out upstream tests. Update the pinned tree and the Claude plugin separately:

```bash
pstack-pi --update
claude plugin update pstack@cursor-plugins
```

### WakaTime

Every harness reports to WakaTime through its own plugin, each of which installs `wakatime-cli` under `~/.wakatime` and reads `~/.wakatime.cfg`:

```bash
# pi: npm:pi-wakatime is in settings.json.
# Claude Code: the marketplace and plugin are in settings.json; on a new machine
claude plugin install claude-code-wakatime@wakatime
# codex
codex plugin marketplace add wakatime/codex-cli-wakatime
codex plugin add codex-cli-wakatime@wakatime
```

Since November 2026 WakaTime accepts API keys only on the endpoints plugins use (heartbeats, today's total); anything reading the rest of its API needs OAuth.

## Review

In T3, use its diff and PR views. In the terminal, Hunk reviews my own agents' changes and tuicr reviews other people's PRs. See [docs/pr-review.md](docs/pr-review.md).

Hunk's extensions are copied, not linked: Hunk resolves their imports relative to the real path, which a Stow link breaks.

```bash
mkdir -p ~/.config/hunk/extensions
cp -R ~/dotfiles/hunk/extensions/* ~/.config/hunk/extensions/
```

## Herdr

Herdr has two parts. The desktop app, `herdr-app`, draws spaces, tabs and panes. Its core, `herdr-core` (`hc`), runs the terminals and keeps them alive when the window closes. The desktop installs the app from herdr.dev; it updates itself and brings its own `hc`. The M75q gets `herdr-core` from its Nix profile, and the desktop opens it as a machine (`hc machine add m75q`), so its spaces sit beside the local ones.

- `herdr-app` (desktop and laptop) holds the work-board layout, its mods, and `keys.json`. `worktree-wt` is a fork of Herdr's shipped worktree dialog that creates and removes worktrees with worktrunk; `spaces-wt`, `tabs-wt`, `menu-wt` and `new-menu-wt` are forks only so that they open it, and the layout uses them (its `terminal_menu` too). Each clone's `mod.json` records the Herdr version it came from (`cloned_from`): when Herdr changes the originals, diff them against that version and carry the changes over. Stow it after the app's first start, without `--no-folding`: each mod is linked as a whole directory, while `layouts/` and `mods/` stay real because the app writes its own files there.
- `branch-pr` (in `herdr-app`) is the PR panel from [munza/herdr-mods](https://github.com/munza/herdr-mods/tree/main/branch-pr), vendored with a patch so its checkouts go through worktrunk (its `UPSTREAM.md` lists the patches and how to update). The board's "PR details" opens it in a drawer beside the columns, and the workspace's PRs button opens it beside Files and Changes. It calls `gh` through a small Go helper, built once per desktop: `go -C ~/.config/herdr-app/mods/branch-pr/helper build -o ../bin/herdr-pr .`
- `prs` (in `herdr-app`) is the trial PR panel from [PostHog/herdr](https://github.com/PostHog/herdr/tree/main/pull-requests), vendored with its `Pull-Requests` layout and patched to run pi, worktrunk, and the `pr-fix` and `pr-review` templates (its `UPSTREAM.md` lists the patches). See [docs/pr-review.md](docs/pr-review.md).
- Herdr hot-reloads only the mod folders it saw when it started, so restart the app after linking a new mod.
- `herdr-core` holds templates for `hc run`. The work board dispatches `pr-fix` to fix a PR and `pr-modernize` to bring an old one up to date (with the `modernize` skill). The PR panel's agent reviews run `pr-review`, and its conflict workflow runs `pr-conflicts` on Sonnet. hc reads a template on the machine the agent runs on, so both machines stow the package.

The herdr TUI is retired. The M75q keeps it only for firstmate, whose homes still use its herdr backend: the `herdr` package (config and plugins), `herdr` in `nix/hosts/m75q.nix`, and `herdr.service`. Remove them once firstmate's homes move to the hc backend (`config/backend` holds `hc`).

### Dev servers over Tailscale (M75q)

The M75q has no browser of its own, so `m75q/.config/fish/conf.d/portless.fish` sets `PORTLESS_TAILSCALE=1`. [portless](https://portless.sh/commands#share-on-tailscale) then shares every app it runs through `tailscale serve`, beside its `https://*.localhost` URL, and removes the share when the app stops. Port 443 belongs to the T3 Code server, so each app gets the next free port from 8443. `pnpm dev` prints each tailnet URL, and `portless list` prints them again. Browsers keep cookies per host, not per port, so apps that share the host also share cookies: run one Nova at a time when you test it this way.

In workforce-monorepo, Nova accepts sign-in on both URLs. Its Keycloak must also be reachable from other devices. The same file sets `KC_HOSTNAME`, the URL that the compose Keycloak serves its pages at and issues tokens for. Publish Keycloak at that URL once, then recreate the container:

```bash
tailscale serve --bg --https=8080 http://127.0.0.1:8080
pnpm docker:up   # from a workforce-monorepo checkout that reads KC_HOSTNAME
```

`tailscale serve` runs unprivileged only when this user is Tailscale's operator (`sudo tailscale set --operator=$USER`). A checkout from before `KC_HOSTNAME` existed expects the issuer `http://localhost:8080/realms/pool`, so sign-in fails there until it is rebased. Running `pnpm docker:up` from such a checkout also moves Keycloak back to localhost.

### Browser dashboard: agent-browser (M75q)

agent-browser's dashboard (live view of the agents' browser sessions) runs as `agent-browser-dashboard.service` on `127.0.0.1:4848` and is published on its own port, because it has no base-path support and can't live under a path of the root host:

```bash
systemctl --user enable --now agent-browser-dashboard.service
tailscale serve --bg --https=4848 http://127.0.0.1:4848
```

Open `https://m75q.walrus-saury.ts.net:4848`. Through a proxy it always asks for its token link, which changes on every restart: `journalctl --user -u agent-browser-dashboard -n 20`. Test-account logins for its sessions live in agent-browser's own vault (`agent-browser auth save <name> ... --password-stdin`), not in this repository.

## T3 Code server (M75q)

[T3 Code](https://t3.codes/docs) runs on the M75q as the user service `t3code.service`, at `https://m75q.walrus-saury.ts.net`. It listens on `127.0.0.1:3773` only, and Tailscale Serve publishes it on port 443. Lingering starts it at boot, without a login.

T3 comes from its own installer, not from Nix. The server has to stay close to the version of the apps that connect to it, and the pinned nixpkgs is several releases behind. The apps can also update only a server that T3 installed itself.

```bash
curl -fsSL https://t3.codes/install.sh | T3CODE_VERSION=0.1.17 sh
mkdir -p ~/.config/systemd/user/t3code.service.d ~/.local/share/t3code
stow --no-folding --target="$HOME" m75q
t3-apply-settings
t3 service install    # writes and starts t3code.service
tailscale serve --bg --https=443 http://127.0.0.1:3773

for repo in EBSCO-Nexus/workforce-monorepo ianseddon/homelab; do t3 project add ~/src/github.com/$repo; done
t3 project add ~/dotfiles

t3 pair --tailscale   # on the M75q, once per device: prints a QR code and a link
```

A pairing link gives full control of the server, so treat it as a password. `t3 auth session list` and `t3 auth session revoke <id>` manage the paired devices. Do not turn on `t3 up --lan`, and do not link another machine into this server: its agents must not reach the other machines.

- **Settings:** `m75q/.local/share/t3code/settings.json` holds the tracked settings. T3 rewrites its own file and can keep secrets there, so `t3-apply-settings` merges the tracked values into `~/.t3/userdata/settings.json` instead of linking it. Run it again after an edit; the server does not need a restart.
- **Environment:** T3 starts agents without fish, so `t3code.service.d/env.conf` repeats the variables that `docker.fish` and `portless.fish` set. Change both together.
- **Clones:** a repository cloned from T3 goes to `~/src/<host>/<owner>/<repo>`, as with `ghq`.
- **Antigravity:** T3 keeps its own Google sign-in, separate from `agy`. Sign in under Settings, Providers.
- **Update:** `t3 update`, or **Update server** in an app. Both restart the server; running threads continue afterwards.

T3's worktrees differ from worktrunk's in three ways:

- **Folder name:** T3 uses `~/.worktrees/<repo>/<start of the branch>-<hash>`. When T3 picks the branch name, the folder keeps the temporary name `t3-<id>-<hash>`. `wt list`, `wt switch` and `wt remove` find these worktrees by branch, so they still work.
- **Start hooks:** the **Worktrunk hooks** action runs `wt hook pre-start` and `wt hook post-start` in each new worktree, and the agent waits for it. A project with its own actions replaces this default, so add the action there too. A new project hook asks for approval in the thread's terminal; `wt config approvals add` approves it beforehand.
- **Remove hooks:** T3 removes a worktree with plain Git, so `pre-remove` and `post-remove` do not run, and the branch stays. Use `wt remove <branch>` instead.

For a worktree with worktrunk's exact path, run `wt switch --create <branch>` first, then choose that branch in T3's branch menu.

## Secrets

Each machine keeps its agent API keys in `~/.config/agent-secrets/agents.enc.json`. SOPS encrypts the file to that machine's own age key. Keep both files outside Git. Anyone who can read both files can recover the credentials. Rotate exposed keys at the provider and update every machine that uses them.

Run these commands in Fish. On first use, create the directory and key. Enter the credentials in the editor as a flat JSON object with environment variable names and nonempty single-line string values. Repeat the last command to rotate them.

```fish
set dir ~/.config/agent-secrets
install -d -m 700 $dir
age-keygen -o $dir/key.txt
SOPS_AGE_KEY_FILE=$dir/key.txt sops edit --age (age-keygen -y $dir/key.txt) $dir/agents.enc.json
```

The Fish wrapper for pi runs `with-agent-secrets pi` to pass credentials to the child process. Start a fresh shell after changing the helpers. Test a lookup with `agent-secret CLIPROXYAPI_API_KEY >/dev/null` to avoid printing the key.

Claude Code's `apiKeyHelper` is `fish -c 'agent-secret CLIPROXYAPI_API_KEY'`. pi's `auth.json` isn't tracked, so set its `cpa` key once per machine; this also covers pi started without the fish function, such as firstmate's workers:

```bash
jq '.cpa = {type: "api_key", key: "!fish -c '\''agent-secret CLIPROXYAPI_API_KEY'\''"}' ~/.pi/agent/auth.json > /tmp/auth.json \
  && install -m 600 /tmp/auth.json ~/.pi/agent/auth.json && rm /tmp/auth.json
```

SSH keys live in Proton Pass, vault `SSH`, and only the desktop serves them: `proton-pass-agent.service` runs `pass-cli ssh-agent` on `$XDG_RUNTIME_DIR/proton-pass-agent.sock`, and `~/.ssh/config` (not tracked) points `IdentityAgent` there and names each host's key by its `.pub` file with `IdentitiesOnly yes`. New or rotated keys appear within 30 seconds of being saved to the vault. The CLI is never signed in on M75q, where agents run unattended. Keys must be stored without a passphrase (the vault encrypts them); the agent skips passphrase-protected ones. The CLI signs in with a personal access token that can only view the `SSH` vault, not the whole account, so the session stored on the desktop can't read the other vaults. Tokens last at most a year: renew with `pass-cli personal-access-token renew` (from a full `pass-cli login`, then switch back). New keys are added in the Proton Pass app.

pass-cli encrypts its stored session with a key that it keeps in GNOME Keyring. `environment.d/50-proton-pass.conf` sets `PROTON_PASS_LINUX_KEYRING=dbus` for the systemd user units and the whole Hyprland session. `system/pam/greetd` unlocks the `login` keyring with the login password. The agent starts with `graphical-session.target`, after that unlock. pass-cli's default kernel keyring is cleared on reboot, and pass-cli then deletes the session (see [Troubleshooting](#the-ssh-agent-is-logged-out-after-a-reboot)). Setting up a machine:

```bash
sudo pacman -S --needed gnome-keyring
sudo install -m 0644 system/pam/greetd /etc/pam.d/greetd
stow --no-folding --target="$HOME" proton-pass
# Log out and back in: PAM creates the login keyring and the session gets the environment.
pass-cli login    # full account, once, to create the token
pass-cli personal-access-token create --name <machine>-ssh-agent --expiration 1y
pass-cli personal-access-token access grant --personal-access-token-name <machine>-ssh-agent --vault-name SSH --role viewer
pass-cli logout
read -s -P 'token: ' pat; pass-cli login --pat $pat; set -e pat
systemctl --user enable --now proton-pass-agent.service
```

Use `enable`, never `reenable`, for this unit: it is a link into the dotfiles, and `disable` deletes that link. Re-stow if it goes missing.

OAuth logins stay with each tool on each machine (pi's `/login`, `claude`, `codex login`, `agy`), because the tools refresh and rewrite those tokens themselves. The AWS CLI's configuration stays out too, since `~/.aws/config` names account IDs and SSO URLs: copy it between machines (mode 0600) and sign in on the headless host with a device code:

```bash
aws sso login --use-device-code --sso-session <name>
```

## Troubleshooting

### Hyprlock rejects the correct password

`pam_faillock` keeps one per-user tally (`/run/faillock/$USER`, `deny=3`, `unlock_time=600`). Failed prompts from any service share it, including `sudo` without a TTY: an agent shell or a `paru`/`pacman` retry loop logs `pam_unix(sudo:auth): conversation failed` every few minutes and drains the tally, and Hyprlock then refuses the correct password.

```bash
faillock --user $USER
journalctl -b -g 'authentication failure|conversation failed|faillock' -o short-iso
faillock --user $USER --reset   # no root needed
```

`system/pam/hyprlock` removes faillock from the locker's stack, so unrelated failures can't lock a live session: `sudo install -m 0644 system/pam/hyprlock /etc/pam.d/hyprlock`. Run package managers in a real terminal, not a detached shell.

### The SSH agent is logged out after a reboot

`journalctl --user -u proton-pass-agent` shows `Local encryption key not found but local data exists. Forcing logout`, then `This operation requires an authenticated client` every 10 seconds. pass-cli could not read its session key, so it deleted the session. Common causes:

- `PROTON_PASS_LINUX_KEYRING` is not `dbus` for that run. Check `systemctl --user show-environment` and `echo $PROTON_PASS_LINUX_KEYRING`. A single `pass-cli` command without it looks in the kernel keyring and logs out.
- The `login` keyring is locked or missing. Its password must match the login password, and `/etc/pam.d/greetd` must contain the `pam_gnome_keyring` lines from `system/pam/greetd`. Check with `busctl --user get-property org.freedesktop.secrets /org/freedesktop/secrets/collection/login org.freedesktop.Secret.Collection Locked`.

Fix the cause, then sign in again with the token (see [Secrets](#secrets)) and run `systemctl --user restart proton-pass-agent`.

### Screen sharing fails

Apps share the screen through `xdg-desktop-portal-hyprland` and PipeWire. If only one app fails, check that app first: it must run as a native Wayland client to share anything but XWayland windows.

```bash
hyprctl clients -j | jq '.[] | {class, xwayland}'   # xwayland must be false
systemctl --user status pipewire wireplumber xdg-desktop-portal xdg-desktop-portal-hyprland
journalctl --user -b -u xdg-desktop-portal -u xdg-desktop-portal-hyprland -u pipewire -u wireplumber
systemctl --user show-environment | grep -E '^(WAYLAND_DISPLAY|XDG_CURRENT_DESKTOP|XDG_SESSION_TYPE)='
```

UWSM exports these variables, so don't add `dbus-update-activation-environment` or set them by hand, as older guides suggest. Don't install `xdg-desktop-portal-wlr` either.
