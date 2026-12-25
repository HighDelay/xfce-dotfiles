# XFCE Dotfiles
**English** | [Tiếng Việt](README_vi.md)

My XFCE setup for Arch Linux, based on my [Hyprland/bspwm dotfiles](https://github.com/HighDelay/dotfiles). It keeps the same crimson colours, wallpaper, Rofi menus, Kitty config and most shortcuts, on a normal desktop with floating windows.

![Default crimson look](screenshots/crimson-dark.jpg)

The default look. With any other wallpaper, the colours change to match it:

| Purple wallpaper, dark | Same wallpaper, light |
| --- | --- |
| ![Purple wallpaper, dark](screenshots/purple-dark.jpg) | ![Same wallpaper, light](screenshots/purple-light.jpg) |
| **Green wallpaper, dark** | **Rofi app launcher** |
| ![Green wallpaper, dark](screenshots/green-dark.jpg) | ![Rofi app launcher](screenshots/rofi.jpg) |

## Install

Run as your normal user, from a TTY or any session other than XFCE (XFCE overwrites its settings when it closes):

```shell
git clone https://github.com/HighDelay/xfce-dotfiles/
cd xfce-dotfiles
bash install.sh --dry-run
bash install.sh
```

This upgrades the system and installs everything in [`packages.txt`](packages.txt) with `yay` or `paru` (it builds `yay` if you have neither), sets up zsh, then copies the configs, and the [wallpapers](wallpapers) to `~/Pictures/Wallpapers`. Files it replaces are backed up in `~/.local/state/xfce-dotfiles/backups/`.

```shell
bash install.sh --configs-only    # Copy files only
bash install.sh --packages-only   # Install packages and oh-my-zsh only
bash uninstall.sh                 # Undo the last install and restore your old files
```

Start it with `startx`, or choose **Xfce Session** in your display manager. To start it when you log in on TTY1, add this to `~/.zprofile`:

```shell
if [ -z "$DISPLAY" ] && [ "$XDG_VTNR" = 1 ]; then
  exec startx
fi
```

## Look

| Part | Theme | Where it comes from |
| --- | --- | --- |
| GTK and window borders | Crimson-Rose, based on [Orchis](https://github.com/vinceliuice/Orchis-theme) | This repo |
| Icons | [Papirus-Dark](https://github.com/PapirusDevelopmentTeam/papirus-icon-theme) with red folders | Arch package |
| Cursor | [Capitaine Cursors (light)](https://github.com/keeferrourke/capitaine-cursors) | Arch package |
| Notifications | Crimson-Rose | This repo |
| Dock | [plank-reloaded](https://github.com/zquestz/plank-reloaded) with a Crimson-Rose theme | AUR, theme in this repo |
| Panel colours | `~/.config/gtk-3.0/gtk.css` | This repo |

The GTK theme is a modified copy of Orchis-Red-Dark by vinceliuice, under GPL-3.0 (see `COPYING` in the theme folder). The original files come from `release/Orchis-Red.tar.xz` at commit `a4c48a42`. The hard-coded colours are now names, defined in `gtk-3.0/colors.css` and `gtk-4.0/colors.css`.

## Colours from your wallpaper

Set a wallpaper in Settings > Desktop and the desktop takes its colours: GTK apps, window borders, panel, dock, Rofi, Kitty, notifications and folder icons. [matugen](https://github.com/InioX/matugen) picks them the way Material You does on Android. `default.png`, the starting wallpaper, keeps the crimson colours.

The sun/moon button in the panel or `Super+Shift+T` switches between dark and light. For the rest there is a command:

```shell
~/.config/xfce4/scripts/colors.sh crimson            # Always crimson, whatever the wallpaper
~/.config/xfce4/scripts/colors.sh wallpaper          # Follow the wallpaper again
~/.config/xfce4/scripts/colors.sh style expressive   # Or vibrant (default), tonal-spot, content, monochrome...
```

* Some open GTK4 apps may need a restart. Apps with their own themes, such as Discord and Edge, don't take the colours.
* Papirus folders come in fixed colours, so the nearest one is used.
* If you pick another GTK, border, icon or dock theme yourself, the script leaves it alone.
* The palettes and templates are in `~/.config/xfce4/colors/`.

## Shortcuts

| Keys | Action |
| --- | --- |
| `Super+Enter` / `Super+E` | Kitty / Thunar |
| `Super+Space` / `Super+Tab` | App launcher / window list |
| `Super+V` | Clipboard history |
| `Super+W` / `F` / `M` / `N` / `D` | Close / fullscreen / maximize / minimize / show desktop |
| `Super+Arrows` or `H J K L` | Tile the window to that side |
| `Super+1`–`0` | Go to workspace |
| `Super+Shift+1`–`0` | Move window to workspace |
| `Super+Shift+Left` / `Right` | Move window to the previous / next workspace |
| `Super+Shift+H` / `L` | Move window to the left / right monitor |
| `Super` + left / right drag | Move / resize window |
| `Print` / `Ctrl+Print` / `Super+Shift+S` | Screenshot: screen / window / region |
| `Super+Shift+T` | Switch between dark and light |
| `Alt+F4` | Power menu |
| `Ctrl+Alt+L` / `Super+Alt+Q` | Lock / log out |

There are 5 workspaces. For more, raise the count in Settings > Workspaces; the names and shortcuts go up to 10.

## Good to know

* The dock is always visible, and maximized windows stop above it. Drag apps onto it to pin them, and `Ctrl`+right-click it for settings, including auto-hide. The first login applies my defaults; to apply them again, delete `~/.local/state/xfce-dotfiles/dock-configured`.
* zsh uses [oh-my-zsh](https://github.com/ohmyzsh/ohmyzsh) with [autosuggestions](https://github.com/zsh-users/zsh-autosuggestions), [syntax highlighting](https://github.com/zsh-users/zsh-syntax-highlighting), [extra completions](https://github.com/zsh-users/zsh-completions) and the [Powerlevel10k](https://github.com/romkatv/powerlevel10k) prompt. The installer clones them into `~/.oh-my-zsh`, skips any that are already there, and makes zsh your login shell. The first terminal you open asks how the prompt should look; run `p10k configure` to change it later. `uninstall.sh` restores your old `.zshrc` but keeps `~/.oh-my-zsh` and the login shell.
* Desktop icons are off. Turn them on in Settings > Desktop > Icons.
* [picom](https://github.com/yshui/picom) handles transparency, blur, rounded corners and animations (`~/.config/picom/picom.conf`). XFCE's own compositor is off, because only one can run at a time. To go back to it, run `pkill picom`, turn picom off in Settings > Session and Startup, and turn on Settings > Window Manager Tweaks > Compositor.
* `mpd.conf` points to my DAC (`hw:2,0`) and music folder. Change both to match your machine.
* Files in `etc/` are not installed. Copy them yourself if you want them: flat mouse acceleration and sound card order.
