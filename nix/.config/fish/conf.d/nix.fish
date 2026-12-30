# Nix owns the development toolchain on every machine, so its profile comes
# before Arch's /usr/bin. Arch keeps the base system, the desktop session, and
# recovery: Bash stays the login shell and needs no Nix profile.
# Inside `nix develop` the shell's own PATH wins.
if not set -q IN_NIX_SHELL; and test -d "$HOME/.nix-profile/bin"
    fish_add_path --path --move "$HOME/.nix-profile/bin"
end

# The profile's completions (share/fish/vendor_completions.d). fish builds its
# search path from XDG_DATA_DIRS before conf.d runs, and SSH logins don't get
# environment.d, so add the directory here as well as exporting the variable.
set -l nix_share "$HOME/.nix-profile/share"
if is_human
    if test -d $nix_share/fish/vendor_completions.d
        contains -- $nix_share/fish/vendor_completions.d $fish_complete_path
        or set -g fish_complete_path $fish_complete_path[1] $nix_share/fish/vendor_completions.d $fish_complete_path[2..]
    end
    # Plugins in the profile (Tide, fzf.fish, done, sponge) live in
    # share/fish/vendor_{functions,conf}.d, which fish also only finds through
    # XDG_DATA_DIRS at startup. When it missed them, load them now.
    if test -d $nix_share/fish/vendor_conf.d; and not contains -- $nix_share/fish/vendor_conf.d $__fish_vendor_confdirs
        set -g fish_function_path $fish_function_path[1] $nix_share/fish/vendor_functions.d $fish_function_path[2..]
        for f in $nix_share/fish/vendor_conf.d/*.fish
            source $f
        end
    end
end
if not contains -- $nix_share (string split : -- "$XDG_DATA_DIRS")
    set -gx XDG_DATA_DIRS $nix_share (string split -n : -- "$XDG_DATA_DIRS"; or printf '%s\n' /usr/local/share /usr/share)
    set -gx XDG_DATA_DIRS (string join : $XDG_DATA_DIRS)
end

# Keep scripts and agents on the Nix profile's Node 24.
if is_human; and command -q mise
    mise activate fish | source
end
