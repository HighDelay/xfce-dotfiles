#!/usr/bin/env bash
# Runs at login. XFCE stores wallpapers per monitor name, which cannot be known
# in advance, so give any monitor without one of its own the bundled wallpaper.
wallpaper="$HOME/Pictures/Wallpapers/default.png"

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
