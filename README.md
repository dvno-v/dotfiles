# dotfiles

A Gruvbox Material desktop for **KDE Plasma 6** on Arch, CachyOS, Fedora and [openSUSE](#opensuse-tumbleweed-and-leap-16). The clock and CPU/RAM cards use cream text and muted taupe accents. The floating dock uses monochrome icons, and the top bar shows the current track beside a running cat.

| Folder | Contents | Default destination |
| --- | --- | --- |
| [kde](kde/) | Plasma theme, colour scheme, nine widgets and installer | `~/.local/share/` |
| [rofi](rofi/) | App launcher and matching theme | `~/.config/rofi/` |
| [fish](fish/) | Shell config, prompt settings and aliases | `~/.config/fish/` |
| [kitty](kitty/) | Terminal with Tokyo Night colours | `~/.config/kitty/` |
| [fastfetch](fastfetch/) | System information and custom logo | `~/.config/fastfetch/` |

For the desktop alone, install the packages and font, clone the repo and skip to [KDE Plasma](#5-kde-plasma-gruvbox-flat). To keep your current panels, use [the widgets-only install](#keep-your-existing-panels).

## 1. Install packages

Start with a working Plasma 6 session. The commands below include the optional shell and terminal tools. Run them in Bash.

### Arch / CachyOS

```sh
sudo pacman -S --needed git fish kitty fastfetch eza rofi ttf-jetbrains-mono-nerd qt6-tools flatpak libksysguard ksystemstats
```

### Fedora (43 or 44)

Start from the Fedora KDE Plasma Desktop edition.

```sh
sudo dnf install git fish kitty fastfetch eza rofi qt6-qttools
```

Continue with [the font install](#jetbrains-mono-nerd-font-on-fedora-and-opensuse).

### openSUSE Tumbleweed and Leap 16

Choose KDE Plasma during installation. From a terminal in Plasma, install the shared packages. [`qt6-tools-qdbus`](https://forums.opensuse.org/t/how-to-run-q-dbus-for-qt5-6-from-cli/168068/5) provides the Qt 6 D-Bus client. The CPU/RAM card needs both the KSysGuard QML imports and the sensor service.

```sh
sudo zypper refresh
sudo zypper install git kitty qt6-tools-qdbus libksysguard6-imports ksystemstats6 curl tar xz fontconfig
```

Install **one** launcher package. On Tumbleweed, use rofi 2 with native Wayland support.

```sh
sudo zypper install rofi
```

On Leap 16, check `zypper info rofi`. For rofi 2 or an X11 session, use the same command as Tumbleweed. For rofi 1.x on Wayland (including [Leap 16.0](https://manpages.opensuse.org/Leap-16.0/rofi-wayland/rofi.1.en.html)), use the Wayland build instead.

```sh
sudo zypper install rofi-wayland
```

For the optional fish config, install its tools too.

```sh
sudo zypper install fish fastfetch eza flatpak
```

For the optional NVIDIA panel widget, install its dependencies before using `--dgpu`.

```sh
sudo zypper install python3 plasma5support6 kde-cli-tools6
```

Install the font below, then follow [step 2](#2-clone-the-repo) and [step 5](#5-kde-plasma-gruvbox-flat). Run the KDE installer as your **regular desktop user**. It finds `qdbus6`, `qdbus-qt6` or the Qt 6 binary under `/usr/lib64/qt6/bin/` or `/usr/lib/qt6/bin/`.

### JetBrains Mono Nerd Font on Fedora and openSUSE

The clock, music controls, rofi and terminal use this font. Skip the download if `fc-list 'JetBrainsMono Nerd Font' family` already lists it.

```sh
mkdir -p "$HOME/.local/share/fonts/JetBrainsMonoNerdFont"
curl -fL https://github.com/ryanoasis/nerd-fonts/releases/latest/download/JetBrainsMono.tar.xz \
    | tar -xJ -C "$HOME/.local/share/fonts/JetBrainsMonoNerdFont"
fc-cache -f
fc-match 'JetBrainsMono Nerd Font'
```

## 2. Clone the repo

```sh
git clone https://github.com/dvno-v/dotfiles.git ~/dotfiles
cd ~/dotfiles
```

Run the remaining commands from the repo root. If you already have a clone, run `git pull --ff-only` there. The `cp -i` commands ask before replacing existing files.

## 3. fish

```sh
mkdir -p ~/.config/fish
cp -i fish/config.fish fish/fish_variables ~/.config/fish/
chsh -s "$(command -v fish)"
```

Log out and back in for the shell change to take effect. On CachyOS, copying this file replaces the stock fish setup.

### Prompt

[Pure](https://github.com/pure-fish/pure) shows the full path on one line and `❯` on the next. CachyOS ships it as `fish-pure-prompt`. On other systems you can install it with [Fisher](https://github.com/jorgebucaran/fisher).

```sh
fish -c 'curl -fsSL https://raw.githubusercontent.com/jorgebucaran/fisher/main/functions/fisher.fish | source && fisher install jorgebucaran/fisher pure-fish/pure'
```

Open a new terminal to see it. Without Pure, the default prompt also shows full folder names.

- Interactive shells open with Fastfetch and no greeting.
- `ll` uses eza with icons. Other shortcuts include `la`, `l`, `..` and `...`.
- `cp`, `mv` and `rm` ask before overwriting or deleting.
- Git shortcuts include `g`, `gs`, `ga`, `gc "message"`, `gp`, `gl`.
- `update-all` uses pacman on Arch, dnf on Fedora, [`zypper dup` on Tumbleweed and `zypper update` on Leap](https://en.opensuse.org/System_Updates). It also updates Flatpaks if installed.

## 4. kitty and fastfetch

```sh
mkdir -p ~/.config/kitty ~/.config/fastfetch
cp -i kitty/kitty.conf ~/.config/kitty/
cp -i fastfetch/config.jsonc fastfetch/logo.txt ~/.config/fastfetch/
```

Fastfetch loads its logo from `~/.config/fastfetch/logo.txt`. Keep both files together.

## 5. KDE Plasma Gruvbox Flat

### Keep your existing panels

This copies or updates the nine widget packages and backs up any previous versions. It leaves the layout, theme and shortcuts alone. You can also use this after pulling updates.

```sh
bash kde/install.sh --widgets-only
```

Log out and back in to refresh loaded widgets. Use **Edit Mode → Add Widgets** to place any new ones. Add **Desktop Clock** and **CPU & RAM** to the desktop. Add **Gruvbox Dock Style** to the same panel as **Icons-Only Task Manager**. The style widget hides itself outside edit mode. To dim below Plasma's minimum, replace **Brightness and Color** in your panel with **Deep Brightness**.

### Install the full desktop

**This replaces all panels across all monitors** with a top bar and left dock on screen 0. It keeps existing desktop widgets, reuses the clock and CPU/RAM cards if present and leaves the wallpaper alone. Run one of the following commands from a terminal inside Plasma.

```sh
bash kde/install.sh
```

For a laptop with a discrete NVIDIA GPU, use this variant to include **dGPU Watch** in the top bar. It needs Python 3, `kstart` and the Plasma 5 Support module for Plasma 6. The widget can quit or restart an application after a second click.

```sh
bash kde/install.sh --dgpu
```

The installer applies Gruvbox Flat, enables KWin blur and assigns **Alt+Space** to rofi. **Alt+F2** still opens KRunner. [layout.js](kde/layout.js) builds the new panels before removing the old ones. Plasma may need a logout and login to refresh an already loaded widget.

| Location | What to expect |
| --- | --- |
| Desktop | A 320 × 240 clock above a 320 × 208 system monitor. Both have a 92% tint, subtle wallpaper blur and muted `#b3a28b` accents. |
| Top bar | App launcher, numbered workspaces, active app name, centred clock, Now Playing, Night Cat, Deep Brightness and available status controls. Click the cat to pause it. |
| Now Playing | The track title appears when a media player reports a track. Click for artist, album and controls. |
| Deep Brightness | The slider keeps going past the backlight's minimum. Left of the notch, a click-through black layer darkens the screen further. Scroll the sun icon to adjust, middle-click to toggle the extra dim, or press the brightness-up key to clear it. The popup also has Night Light and keyboard backlight controls. |
| Left dock | Default browser, default file manager and Kitty. Gruvbox Dock Style hides unread counts and draws local icons for common apps. Other icons use a tint on accelerated desktops. Audio and progress controls stay available. |

### Backups and recovery

Each run prints a private backup path under `~/kde-theme-backup-*`. It saves previous widget packages under `data/plasma/plasmoids/`. A full install also backs up existing colour and theme files, the rofi launcher and the affected Plasma, shortcut and rofi settings.

To restore, log out of Plasma and use a text console. Set `backup` to the exact path printed by the run you want to undo. Copy only the directories that exist.

```sh
backup="$HOME/kde-theme-backup-REPLACE-WITH-YOUR-RUN"
if [ -d "$backup/config" ]; then cp -a "$backup/config/." "${XDG_CONFIG_HOME:-$HOME/.config}/"; fi
if [ -d "$backup/data" ]; then cp -a "$backup/data/." "${XDG_DATA_HOME:-$HOME/.local/share}/"; fi
```

Log back in. Files that were new to this install can remain available in Add Widgets. To remove just the dock styling, remove **Gruvbox Dock Style** in edit mode and keep **Icons-Only Task Manager**.

### Compatibility

The reference desktop runs Plasma 6.8 on CachyOS. The full layout and repeat installs were tested in a virtual Plasma 6.8 session. Fedora and openSUSE remain untested.

- If the dock is missing a launcher, set a default browser and file manager in System Settings and check that Kitty is installed.
- Dock styling and Now Playing use Plasma internals that can change between releases. The stock task manager still handles launching apps.
- Deep Brightness draws its extra dim as a layer over each screen, so it appears in screenshots and screen shares. The cursor and lock screen stay at normal brightness, and a Plasma restart clears the dim.
- Software rendering keeps the cards translucent but skips the wallpaper blur. The installer leaves your cursor, system icon theme and wallpaper unchanged.

## 6. rofi on its own

The full KDE installer already installs rofi's config. For rofi alone, run the following.

```sh
mkdir -p ~/.config/rofi/themes
cp -i rofi/config.rasi ~/.config/rofi/
cp -i rofi/themes/gruvbox-flat.rasi ~/.config/rofi/themes/
```

Then bind `rofi -show drun` to a key in System Settings → Keyboard → Shortcuts.
