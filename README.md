# XFCE Dotfiles
**English** | [Tiếng Việt](README_vi.md)

My XFCE setup for Arch Linux, based on my [Hyprland/bspwm dotfiles](https://github.com/HighDelay/dotfiles). It keeps the same crimson colours, wallpaper, Rofi menus, Kitty config and most shortcuts, on a normal desktop with floating windows.

## Install

Run as your normal user, from a TTY or any session other than XFCE (XFCE overwrites its settings when it closes):

```shell
git clone https://github.com/HighDelay/xfce-dotfiles/
cd xfce-dotfiles
bash install.sh --dry-run
bash install.sh
```

This upgrades the system and installs everything in [`packages.txt`](packages.txt) with `yay` or `paru` (it builds `yay` if you have neither), sets up zsh, then copies the configs. Files it replaces are backed up in `~/.local/state/xfce-dotfiles/backups/`.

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
| GTK and window borders | [Orchis-Red-Dark](https://github.com/vinceliuice/Orchis-theme) | Bundled, prebuilt by its author |
| Icons | [Papirus-Dark](https://github.com/PapirusDevelopmentTeam/papirus-icon-theme) with red folders | Arch package |
| Cursor | [Capitaine Cursors (light)](https://github.com/keeferrourke/capitaine-cursors) | Arch package |
| Notifications | Crimson-Rose | This repo |
| Dock | [plank-reloaded](https://github.com/zquestz/plank-reloaded) with a Crimson-Rose theme | AUR, theme in this repo |
| Panel colours | `~/.config/gtk-3.0/gtk.css` | This repo |

Orchis is by vinceliuice, under GPL-3.0 (see `COPYING` in the theme folder). The files come from `release/Orchis-Red.tar.xz` at commit `a4c48a42`.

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
