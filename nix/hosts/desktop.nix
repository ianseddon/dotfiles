# Desktop: the Arch + Hyprland workstation. Its profile is
# `packages.x86_64-linux.desktop`. Arch keeps the desktop session, the system
# Docker daemon, and GUI apps; this adds what only the desktop should have.
{ pkgs, dev }:
let
  # The package doesn't install its completions; generate them as dev.nix does.
  passCliCompletions = pkgs.runCommand "pass-cli-fish-completions" { } ''
    dir=$out/share/fish/vendor_completions.d
    mkdir -p $dir
    HOME=$TMPDIR ${pkgs.proton-pass-cli}/bin/pass-cli completions fish > $dir/pass-cli.fish
  '';

  # Himalaya 3 rewrote the CLI and config around JMAP and JSON output, and
  # nixpkgs still ships 2.2.1. Delete this override once pkgs.himalaya.version
  # reaches 3.0.0; the assertion below fails the build to say so.
  himalaya =
    assert pkgs.lib.versionOlder pkgs.himalaya.version "3.0.0";
    pkgs.himalaya.overrideAttrs (
      finalAttrs: previousAttrs: {
        version = "3.0.0";
        src = pkgs.fetchFromGitHub {
          owner = "pimalaya";
          repo = "himalaya";
          tag = "v${finalAttrs.version}";
          hash = "sha256-cFWCnXgFFQ8ciyhGhJXRKaOvCRBDtuUMBjZSsgLAQio=";
        };
        cargoHash = "sha256-uMdU0l5A/BYPNyJt1Oh2MH+0xTxwwpZ9W6u/mH8a+Zk=";
        # Upstream's own package.nix ships the commented sample config.
        postInstall = previousAttrs.postInstall + ''
          install -Dm644 config.sample.toml "$out"/share/doc/himalaya/config.sample.toml
        '';
      }
    );
in
dev
++ (with pkgs; [
  # Proton Pass CLI, for its SSH agent. Desktop only: a signed-in vault on
  # m75q would be in reach of every unattended agent there.
  proton-pass-cli
  passCliCompletions
  # Backups to BorgBase (the `borgmatic` Stow package). borgmatic runs its own
  # borg; borgbackup puts the same borg on PATH for restores.
  borgmatic
  borgbackup
  # Mail CLI for Fastmail over JMAP (the `himalaya` Stow package). Desktop
  # only, like pass-cli: its token in GNOME Keyring stays off m75q.
  himalaya
])
