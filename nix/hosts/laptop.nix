# Laptop: the Arch laptop (ROG Zephyrus G14). Its profile is
# `packages.x86_64-linux.laptop`. Arch keeps the desktop session, the system
# Docker daemon, hardware tooling, and GUI apps; this adds what only the laptop
# should have.
{ dev, ... }:
dev
