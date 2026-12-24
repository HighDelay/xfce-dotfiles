#!/usr/bin/env bash
# Save a screenshot to ~/Pictures and copy it to the clipboard.
case ${1:-} in
    full)   mode=-f; what=Fullscreen ;;
    region) mode=-r; what=Region ;;
    window) mode=-w; what=Window ;;
    *) printf 'Usage: %s {full|region|window}\n' "${0##*/}" >&2; exit 1 ;;
esac
mkdir -p "$HOME/Pictures"
file="$HOME/Pictures/$(date +'%Y-%m-%d_%H-%M-%S').png"
xfce4-screenshooter "$mode" -s "$file"
[[ -s $file ]] || exit 0   # cancelled
xclip -selection clipboard -t image/png -i "$file"
notify-send -i "$file" Screenshot "$what captured"
