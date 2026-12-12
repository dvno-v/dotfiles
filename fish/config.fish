if status is-interactive
    # Commands to run in interactive sessions can go here
    fastfetch
end

# Flatpak additions
if status is-login; or status is-interactive
    set -gx XDG_DATA_DIRS (string join : $XDG_DATA_DIRS /var/lib/flatpak/exports/share $HOME/.local/share/flatpak/exports/share)
end


# --- Useful Aliases ---
# Navigation & Listing
alias ll "eza -la --icons --group-directories-first $argv"
alias l "ls -l"
alias la "ls -A"
alias .. "cd .."
alias ... "cd ../.."

# Convenience & Safety
alias cp "cp -i"
alias mv "mv -i"
alias rm "rm -i"
alias df "df -h"
alias free "free -h"

# Git shortcuts (if you use git)
alias g "git"
alias gs "git status"
alias ga "git add"
alias gc "git commit -m"
alias gp "git push"
alias gl "git log --oneline --graph --decorate"

# Rolling openSUSE snapshots use dup. Leap stays on its current release.
function update-all
    if command -q pacman
        echo '== Pacman update =='; and sudo pacman -Syu
    else if command -q zypper; and grep -Eq '^ID="?opensuse-(tumbleweed|slowroll)"?$' /etc/os-release
        sudo zypper dup
    else if command -q zypper; and grep -Eq '^ID="?opensuse-leap"?$' /etc/os-release
        sudo zypper update
    else if command -q dnf
        echo '== DNF update =='; and sudo dnf upgrade --refresh
    end
    if command -q flatpak
        echo '== Flatpak update =='; and flatpak update -y
    end
end

# Full folder names in the prompt (~/Documents/data/projects, not ~/D/d/projects).
# The Pure prompt (see README) already does this; this covers fish's default prompt.
set -g fish_prompt_pwd_dir_length 0

set fish_greeting
