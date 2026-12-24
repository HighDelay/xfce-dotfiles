#!/usr/bin/env bash
# Runs at login. XFCE stores wallpapers per monitor name, which cannot be known
# in advance, so give any monitor without one of its own the bundled wallpaper.
wallpaper="$HOME/.config/xfce4/wallpaper.png"

while read -r monitor; do
    base="/backdrop/screen0/monitor$monitor/workspace0"
    current=$(xfconf-query -c xfce4-desktop -p "$base/last-image" 2>/dev/null)
    case $current in
        ''|/usr/share/backgrounds/xfce/*)
            xfconf-query -c xfce4-desktop -p "$base/image-style" -n -t int -s 5
            xfconf-query -c xfce4-desktop -p "$base/last-image" -n -t string -s "$wallpaper"
            ;;
    esac
done < <(xrandr --listactivemonitors | awk 'NR > 1 { print $NF }')

# Ask GTK4/libadwaita apps and browsers for their dark style
if command -v gsettings >/dev/null; then
    gsettings set org.gnome.desktop.interface color-scheme prefer-dark
fi
