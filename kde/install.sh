#!/usr/bin/env bash
# Install the Gruvbox Flat setup from a terminal inside Plasma 6.
set -euo pipefail

kde_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
repo_dir=$(dirname -- "$kde_dir")
config_root="${XDG_CONFIG_HOME:-$HOME/.config}"
data_root="${XDG_DATA_HOME:-$HOME/.local/share}"

usage() {
    cat <<'HELP'
Usage: bash kde/install.sh [--widgets-only | --dgpu]

  No option       Install Gruvbox Flat, replace all panels, add desktop cards
                  and assign Alt+Space to rofi.
  --dgpu          Full setup with NVIDIA dGPU Watch in the top bar.
  --widgets-only  Copy the widget packages, keeping your layout and shortcuts.
HELP
}

if (( $# > 1 )); then usage >&2; exit 2; fi
case "${1:-}" in
    --help|-h) usage; exit 0 ;;
    --widgets-only|--dgpu|'') ;;
    *) usage >&2; exit 2 ;;
esac

require_command() {
    command -v "$1" >/dev/null || { printf 'Missing dependency: %s\n' "$1" >&2; exit 1; }
}

find_qdbus() {
    local tool
    for tool in qdbus6 qdbus-qt6 /usr/lib64/qt6/bin/qdbus /usr/lib/qt6/bin/qdbus; do
        if command -v "$tool" >/dev/null && [[ -x $(command -v "$tool") ]]; then
            command -v "$tool"
            return
        fi
    done
    printf '%s\n' 'Install qt6-tools (Arch), qt6-qttools (Fedora) or qt6-tools-qdbus (openSUSE).' >&2
    return 1
}

include_dgpu=false
if [[ ${1:-} == --dgpu ]]; then
    require_command python3
    require_command kstart
    include_dgpu=true
fi

if [[ ${1:-} != --widgets-only ]]; then
    for program in kwriteconfig6 plasma-apply-colorscheme plasma-apply-desktoptheme busctl rofi; do
        require_command "$program"
    done
    qdbus=$(find_qdbus)
    plasma=("$qdbus" org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript)
    if ! "${plasma[@]}" 'print("ok")' >/dev/null 2>&1; then
        printf '%s\n' 'Run this from a terminal inside your logged-in KDE Plasma session.' >&2
        exit 1
    fi
fi
if ! command -v fc-list >/dev/null || [[ -z $(fc-list 'JetBrainsMono Nerd Font' family) ]]; then
    printf '%s\n' 'Install JetBrainsMono Nerd Font for the widget icons. See the README.' >&2
fi

# Keep the config and data backups separate, including previous widget versions.
backup_dir=$(mktemp -d "$HOME/kde-theme-backup-$(date +%Y%m%d-%H%M%S)-XXXXXX")
printf 'Backup: %s\n' "$backup_dir"
backup() {
    local root=$1 area=$2 path=$3
    if [[ -e "$root/$path" ]]; then
        mkdir -p -- "$backup_dir/$area/$(dirname -- "$path")"
        cp -a -- "$root/$path" "$backup_dir/$area/$path"
    fi
}

mkdir -p "$data_root/plasma/plasmoids"
for plasmoid in "$kde_dir"/plasmoids/*/; do
    name=$(basename -- "$plasmoid")
    backup "$data_root" data "plasma/plasmoids/$name"
    cp -rT -- "$plasmoid" "$data_root/plasma/plasmoids/$name"
done
if [[ ${1:-} == --widgets-only ]]; then
    printf '%s\n' 'Widget files installed. Log out and back in to reload existing widgets. Use Add Widgets to place new ones.'
    exit 0
fi

for path in kdeglobals plasmarc plasmashellrc plasma-org.kde.plasma.desktop-appletsrc kwinrc kglobalshortcutsrc rofi; do
    backup "$config_root" config "$path"
done
for path in color-schemes/GruvboxFlat.colors plasma/desktoptheme/gruvbox-flat applications/rofi-launcher.desktop; do
    backup "$data_root" data "$path"
done

install -Dm644 "$kde_dir/color-schemes/GruvboxFlat.colors" "$data_root/color-schemes/GruvboxFlat.colors"
mkdir -p "$data_root/plasma/desktoptheme"
cp -rT -- "$kde_dir/desktoptheme/gruvbox-flat" "$data_root/plasma/desktoptheme/gruvbox-flat"
install -Dm644 "$kde_dir/applications/rofi-launcher.desktop" "$data_root/applications/rofi-launcher.desktop"
install -Dm644 "$repo_dir/rofi/config.rasi" "$config_root/rofi/config.rasi"
install -Dm644 "$repo_dir/rofi/themes/gruvbox-flat.rasi" "$config_root/rofi/themes/gruvbox-flat.rasi"
command -v kbuildsycoca6 >/dev/null && kbuildsycoca6 >/dev/null 2>&1 || true

# Clearing the scheme first forces a re-read after edits.
kwriteconfig6 --file kdeglobals --group General --key ColorScheme ''
plasma-apply-colorscheme GruvboxFlat
plasma-apply-desktoptheme gruvbox-flat
kwriteconfig6 --file kwinrc --group Plugins --key blurEnabled true
"$qdbus" org.kde.KWin /KWin org.kde.KWin.reconfigure

# The flag is a literal boolean controlled by the option above.
"${plasma[@]}" "var gruvboxDgpu = $include_dgpu;
$(<"$kde_dir/layout.js")"

# KRunner keeps Alt+F2 and Search, rofi takes Alt+Space.
# Key codes are Qt key + modifier ints. Flags 6 = SetPresent|NoAutoloading.
accel=(busctl --user call org.kde.kglobalaccel /kglobalaccel org.kde.KGlobalAccel)
"${accel[@]}" setForeignShortcut asai 4 org.kde.krunner.desktop _launch "" "" 2 150994993 16777362 >/dev/null
"${accel[@]}" doRegister as 4 rofi-launcher.desktop _launch "Rofi Launcher" "Launch Rofi" >/dev/null
"${accel[@]}" setShortcut asaiu 4 rofi-launcher.desktop _launch "Rofi Launcher" "Launch Rofi" 1 134217760 6 >/dev/null

printf '%s\n' 'Done. Alt+Space opens rofi. Log out and back in if Plasma is still showing an older widget version.'
