#!/bin/sh
# Used by `startx`. Display managers skip this file but still read ~/.xprofile.
[ -f "$HOME/.xprofile" ] && . "$HOME/.xprofile"
exec startxfce4
