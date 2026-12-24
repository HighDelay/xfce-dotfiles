#!/usr/bin/env bash
# Start the dock. Plank keeps its settings in dconf, not in a file, so apply
# them here on the first run. Later changes made in Plank's own settings stay.
command -v plank >/dev/null || exit 0

marker="$HOME/.local/state/xfce-dotfiles/dock-configured"
if [[ ! -e $marker ]]; then
    dock=net.launchpad.plank.dock.settings:/net/launchpad/plank/docks/dock1/
    if gsettings set "$dock" theme Crimson-Rose; then
        gsettings set "$dock" dock-items "['kitty.dockitem', 'thunar.dockitem', 'microsoft-edge.dockitem', 'discord.dockitem', 'xfce-settings-manager.dockitem']"
        gsettings set "$dock" position bottom
        gsettings set "$dock" gap-size 10
        gsettings set "$dock" icon-size 44
        gsettings set "$dock" zoom-enabled true
        gsettings set "$dock" zoom-percent 135
        gsettings set "$dock" hide-mode none   # always visible; "intelligent" hides it behind windows
        gsettings set "$dock" previews-enabled true
        gsettings set "$dock" show-dock-item false
        mkdir -p "${marker%/*}"
        : > "$marker"
    fi
fi
exec plank
