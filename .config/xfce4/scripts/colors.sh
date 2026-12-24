#!/usr/bin/env bash
# Colours for the whole desktop, taken from the wallpaper.
#   colors.sh toggle | dark | light   switch between dark and light
#   colors.sh wallpaper               follow the wallpaper (the default)
#   colors.sh crimson                 always use the Crimson Rose colours
#   colors.sh style NAME              Material colour style: vibrant, expressive, tonal-spot...
#   colors.sh apply                   build the colours again
#   colors.sh status                  show the current settings
#   colors.sh watch                   follow wallpaper changes (started at login)
#
# The default wallpaper uses the Crimson Rose colours. Any other one gets its own from
# matugen. The results are small generated themes on top of Crimson-Rose; no file that
# the installer copied is changed.
set -uo pipefail
shopt -s nullglob

config="$HOME/.config/xfce4/colors"
state="$HOME/.local/state/xfce-dotfiles/colors"
themes="$HOME/.local/share/themes"
docks="$HOME/.local/share/plank/themes"
icons="$HOME/.local/share/icons"
bundled="$HOME/Pictures/Wallpapers/default.png"
dock=net.launchpad.plank.dock.settings:/net/launchpad/plank/docks/dock1/
marker=.made-by-xfce-dotfiles

say() { printf 'colors: %s\n' "$*" >&2; }
usage() { sed -n '2,9s/^# \{0,1\}//p' "${BASH_SOURCE[0]}"; }

mkdir -p -- "$state" || exit 1

# --- settings -------------------------------------------------------------------------
mode=dark source=wallpaper style=vibrant
load_settings() {
    local name value
    [[ -r $state/settings ]] || return 0
    while read -r name value; do
        case $name:$value in
            mode:dark|mode:light) mode=$value ;;
            source:wallpaper|source:crimson) source=$value ;;
            style:*) [[ $value =~ ^[a-z-]+$ ]] && style=$value ;;
        esac
    done < "$state/settings"
}
save_settings() {
    printf 'mode %s\nsource %s\nstyle %s\n' "$mode" "$source" "$style" > "$state/settings"
}

# --- wallpaper ------------------------------------------------------------------------
# With several monitors, the one changed last decides; otherwise the first that has one.
wallpaper() {
    local property image
    property=$(cat "$state/property" 2>/dev/null)
    for property in "$property" $(xfconf-query -c xfce4-desktop -l 2>/dev/null | grep '/workspace0/last-image$'); do
        [[ -n $property ]] || continue
        image=$(xfconf-query -c xfce4-desktop -p "$property" 2>/dev/null)
        [[ -f $image ]] && { printf '%s' "$image"; return; }
    done
}

# Set $palette to the palette file to use.
choose_palette() {
    local image
    palette="$config/crimson-$mode.palette"
    [[ $source == wallpaper ]] || return 0
    image=$(wallpaper)
    if [[ -z $image ]] || cmp -s -- "$image" "$bundled"; then return 0; fi
    if ! command -v matugen >/dev/null; then
        say 'matugen is not installed; using the Crimson Rose colours.'
        return 0
    fi
    rm -f -- "$state"/wallpaper-*.palette
    if matugen image "$image" -c "$config/matugen.toml" -t "scheme-$style" --source-color-index 0 --fallback-color "#C83C5E" > "$state/matugen.log" 2>&1 &&
        [[ -s $state/wallpaper-$mode.palette ]] && ! grep -qvE '^[a-z_]+ [0-9A-Fa-f]{6}$' "$state/wallpaper-$mode.palette"; then
        palette="$state/wallpaper-$mode.palette"
    else
        say "matugen could not read colours from $image; see $state/matugen.log"
    fi
}

# --- generated files ------------------------------------------------------------------
# Turn the palette into a sed script that fills in the templates.
make_filler() {
    local name hex r g b
    while read -r name hex; do
        r=$((16#${hex:0:2})) g=$((16#${hex:2:2})) b=$((16#${hex:4:2}))
        printf 's/{{%s}}/%s/g\ns/{{%s.rgb}}/%s, %s, %s/g\ns/{{%s.plank}}/%s;;%s;;%s/g\n' \
            "$name" "$hex" "$name" "$r" "$g" "$b" "$name" "$r" "$g" "$b"
    done < "$palette" > "$state/fill.sed"
    # Dark text needs a more solid background when a dark wallpaper shows through.
    if [[ $mode == light ]]; then
        printf 's/{{%s}}/%s/g\n' opacity 0.88 panel_background 'alpha(@cr_low, 0.94)' panel_text '@cr_fg'
    else
        printf 's/{{%s}}/%s/g\n' opacity 0.7 panel_background 'alpha(shade(@cr_window, 0.85), 0.70)' panel_text 'alpha(@cr_fg, 0.6)'
    fi >> "$state/fill.sed"
}
fill() { sed -f "$state/fill.sed" -- "$config/templates/$1"; }

# Empty a directory made by this script, and refuse to touch any other.
fresh_dir() {
    if [[ -e $1 || -L $1 ]]; then
        [[ -f $1/$marker && ! -L $1 ]] || { say "$1 exists and was not made by this script."; return 1; }
        rm -rf -- "$1"
    fi
    mkdir -p -- "$1" && : > "$1/$marker"
}

make_themes() {
    local out="$themes/$1" base="$themes/Crimson-Rose" fg version
    fresh_dir "$out" && fresh_dir "$docks/$1" || return 1
    mkdir -p "$out"/{gtk-3.0,gtk-4.0,xfce-notify-4.0}
    for version in gtk-3.0 gtk-4.0; do
        fill gtk.css | sed "s/@DIR@/$version/" > "$out/$version/gtk.css"
    done
    fill notify.css > "$out/xfce-notify-4.0/gtk.css"
    ln -s ../Crimson-Rose/gtk-2.0 "$out/gtk-2.0"
    sed "s/Crimson-Rose/$1/" "$base/index.theme" > "$out/index.theme"
    cp -r -- "$base/xfwm4" "$out/xfwm4"
    fill themerc >> "$out/xfwm4/themerc"
    fg=$(awk '$1 == "fg" { print $2 }' "$palette")
    sed -i "s/#fff\b/#$fg/g" "$out/xfwm4/"*.svg
    fill dock.theme > "$docks/$1/dock.theme"
}

# Papirus has folders in fixed colours, so pick the one nearest to the accent.
folder_colour() {
    awk '
        function hex(s) { return index("0123456789abcdef", tolower(substr(s, 1, 1))) * 16 + index("0123456789abcdef", tolower(substr(s, 2, 1))) - 17 }
        # Opponent colours: hue and strength count for more than brightness.
        function split_colour(s, out,   r, g, b) {
            r = hex(substr(s, 1, 2)); g = hex(substr(s, 3, 2)); b = hex(substr(s, 5, 2))
            out[1] = (r + g + b) / 3; out[2] = r - g; out[3] = (r + g) / 2 - b
        }
        NR == FNR { if ($1 == "accent") split_colour($2, want); next }
        {
            split_colour($2, have)
            d = 0.5 * (want[1] - have[1]) ^ 2 + (want[2] - have[2]) ^ 2 + (want[3] - have[3]) ^ 2
            if (best == "" || d < min) { min = d; best = $1 }
        }
        END { print best }
    ' "$palette" - <<'EOF'
blue 5294e2
bluegrey 607d8b
brown ae8e6c
carmine a30002
cyan 00bcd4
darkcyan 45abb7
deeporange eb6637
green 87b158
grey 8e8e8e
indigo 5c6bc0
magenta ca71df
nordic 81a1c1
orange ee923a
pink f06292
red e25252
teal 16a085
violet 7e57c2
yellow f9bd30
EOF
}

# An icon theme that only swaps the folders and takes everything else from Papirus.
make_icons() {
    local colour base name out size file link target found dirs= version=3
    colour=$(folder_colour)
    base=Papirus-Dark
    [[ $mode == light ]] && base=Papirus-Light
    icon_theme=$base
    [[ -n $colour && -d /usr/share/icons/$base ]] || return 0
    name="$base-$colour-auto"
    out="$icons/$name"
    if ! grep -qx "X-Made-By-Version=$version" "$out/index.theme" 2>/dev/null; then
        fresh_dir "$out" || return 0
        for size in 22 24 32 48 64; do
            mkdir -p "$out/${size}x$size/places"
            for file in "/usr/share/icons/Papirus/${size}x$size/places/"{folder,user}-"$colour"{,-*}.svg; do
                [[ -e $file ]] || continue
                link=${file##*/}
                ln -s -- "$file" "$out/${size}x$size/places/${link/-$colour/}"
            done
            # Papirus has other names for the same folders, such as folder-publicshare, and
            # some point to another alias. Repeat until every one that leads here is covered.
            found=true
            while "$found"; do
                found=false
                while read -r link target; do
                    [[ -L $out/${size}x$size/places/$target && ! -L $out/${size}x$size/places/$link ]] || continue
                    ln -s -- "$target" "$out/${size}x$size/places/$link" && found=true
                done < <(find "/usr/share/icons/Papirus/${size}x$size/places/" -maxdepth 1 -type l -printf '%f %l\n')
            done
            dirs+="${size}x$size/places,"
        done
        {
            printf '[Icon Theme]\nName=%s\nComment=%s with folders matching the wallpaper\nInherits=%s,hicolor\nDirectories=%s\nX-Made-By-Version=%s\n' \
                "$name" "$base" "$base" "${dirs%,}" "$version"
            for size in 22 24 32 48 64; do
                printf '\n[%sx%s/places]\nContext=Places\nSize=%s\nType=Fixed\n' "$size" "$size" "$size"
            done
        } > "$out/index.theme"
        # Without a cache, the Appearance settings show a warning next to the theme.
        if command -v gtk-update-icon-cache >/dev/null; then gtk-update-icon-cache -q -f "$out" 2>/dev/null; fi
    fi
    icon_theme=$name
}

# Remove the icon themes of earlier wallpapers. The colour in use and the one before it stay,
# in dark and light, because open programs may still be reading them.
clean_icons() {
    local dir colour
    for dir in "$icons/Papirus-"*-auto; do
        colour=${dir%-auto} colour=${colour##*-}
        [[ $1 == *-"$colour"-auto || $2 == *-"$colour"-auto ]] && continue
        if [[ -f $dir/$marker && ! -L $dir ]]; then rm -rf -- "$dir"; fi
    done
}

# --- applying -------------------------------------------------------------------------
# Change a theme setting only while it holds one of our themes, so that a theme you picked
# yourself stays.
set_theme() {
    local channel=$1 property=$2 value=$3 pattern=$4 current
    current=$(xfconf-query -c "$channel" -p "$property" 2>/dev/null)
    [[ -z $current || $current =~ $pattern ]] || return 0
    [[ $current == "$value" ]] || xfconf-query -c "$channel" -p "$property" -n -t string -s "$value"
}

apply() {
    local name=Crimson-Rose current ours='^(Crimson-(Rose|Auto-[12])|Orchis-Red-Dark)$' file palette icon_theme=Papirus-Dark old_icons
    choose_palette
    if [[ $palette != "$config/crimson-dark.palette" ]]; then
        # Programs reload a theme when its name changes, so take turns between two.
        name=Crimson-Auto-1
        current=$(xfconf-query -c xsettings -p /Net/ThemeName 2>/dev/null)
        [[ $current == Crimson-Auto-1 ]] && name=Crimson-Auto-2
        make_filler
        make_themes "$name" || return 1
        make_icons
        for file in kitty.conf rofi.rasi; do
            fill "$file" | sed "s/{{icon_theme}}/$icon_theme/" > "$state/$file.new" && mv -f -- "$state/$file.new" "$state/$file"
        done
        cp -- "$palette" "$state/current.palette"
    else
        rm -f -- "$state"/{kitty.conf,rofi.rasi,current.palette}
    fi

    set_theme xsettings /Net/ThemeName "$name" "$ours"
    # The tray colours its icons when the icon theme changes, so let it get the new theme first.
    sleep 0.4
    old_icons=$(xfconf-query -c xsettings -p /Net/IconThemeName 2>/dev/null)
    set_theme xsettings /Net/IconThemeName "$icon_theme" '^Papirus(-Dark|-Light)?(-[a-z]+-auto)?$'
    set_theme xfwm4 /general/theme "$name" "$ours"
    set_theme xfce4-notifyd /theme "$name" "$ours"
    if command -v gsettings >/dev/null; then
        # Tells GTK4 apps and browsers which style to use
        gsettings set org.gnome.desktop.interface color-scheme "prefer-$mode"
        current=$(gsettings get "$dock" theme 2>/dev/null)
        current=${current//\'/}
        if [[ $current =~ $ours && $current != "$name" ]]; then gsettings set "$dock" theme "$name"; fi
    fi
    pkill -USR1 -u "$UID" -x kitty   # kitty reloads its config
    # The status text, power button and light/dark button of the panel
    if pgrep -u "$UID" -x xfce4-panel >/dev/null; then
        for file in 11 12 13; do xfce4-panel --plugin-event="genmon-$file:refresh:bool:true" 2>/dev/null; done
    fi
    clean_icons "$icon_theme" "$old_icons"
    signature > "$state/applied"
}

# What the current colours depend on
signature() {
    local image
    image=$(wallpaper)
    printf '%s %s %s %s\n' "$mode" "$source" "$style" "$image"
    [[ -n $image ]] && stat -c '%Y %s' -- "$image"
    cat "$config"/*.palette "$config"/templates/* | cksum
}

# One change at a time, whether it comes from a shortcut or from the watcher
locked_apply() {
    (
        flock 9
        load_settings
        if [[ ${1:-} == if-changed && $(signature) == "$(cat "$state/applied" 2>/dev/null)" ]]; then exit 0; fi
        apply
    ) 9> "$state/lock"
}

watch() {
    local line property
    exec 8> "$state/watch.lock"
    flock -n 8 || { say 'already watching.'; exit 0; }
    locked_apply if-changed 8>&-
    stdbuf -oL xfconf-query -c xfce4-desktop -m 8>&- | while read -r line; do
        property=
        # Setting a wallpaper changes several settings at once: wait for a short pause.
        while :; do
            [[ $line == *'/last-image' ]] && property=/${line#*/}
            read -r -t 0.3 line || break
        done
        [[ -n $property ]] || continue
        printf '%s\n' "$property" > "$state/property"
        locked_apply if-changed 8>&-
    done
}

load_settings
case ${1:-} in
    dark|light) mode=$1 ;;
    toggle) if [[ $mode == dark ]]; then mode=light; else mode=dark; fi ;;
    wallpaper|crimson) source=$1 ;;
    style)
        case ${2:-} in
            content|expressive|fidelity|fruit-salad|monochrome|neutral|rainbow|tonal-spot|vibrant) style=$2 ;;
            *) say 'Styles: content expressive fidelity fruit-salad monochrome neutral rainbow tonal-spot vibrant'; exit 1 ;;
        esac ;;
    apply) ;;
    status) printf 'mode %s\nsource %s\nstyle %s\nwallpaper %s\n' "$mode" "$source" "$style" "$(wallpaper)"; exit 0 ;;
    watch) watch; exit 0 ;;
    -h|--help) usage; exit 0 ;;
    *) usage >&2; exit 1 ;;
esac
save_settings
locked_apply
