# pi also sends its copies as OSC 52 (it otherwise does so only over SSH). A
# session shown in another machine's Herdr window then reaches that machine's
# clipboard, while pi's own xclip or wl-copy only fills the clipboard of the
# machine it runs on.
set -gx PI_CLIPBOARD_OSC52 1
