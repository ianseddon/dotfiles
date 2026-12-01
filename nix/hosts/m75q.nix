# M75q: the headless Arch development host, reached over Tailscale SSH.
# Its profile is `packages.x86_64-linux.m75q`: the development tools plus what
# exists because of this machine rather than because of development.
{ pkgs, dev }:
dev
++ (with pkgs; [
  # Rootless engine (dockerd-rootless, run by the stowed user unit) and a
  # CLI wrapped with the compose/buildx plugins; docker-compose keeps the
  # legacy hyphenated command for scripts that still call it.
  docker
  docker-compose
  # Herdr's core (`herdr-core`, `hc`): it runs the terminals that the desktop's
  # Herdr app and the Herdr mobile app show, connecting over SSH.
  herdr-core
  # Legacy: the retired herdr TUI, kept only because firstmate's homes still
  # use its herdr backend (`config/backend`). Its server is herdr.service.
  # Remove it, the unit and the `herdr` package once they move to the hc backend.
  herdr
])
