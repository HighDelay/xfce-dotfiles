#!/usr/bin/env bash
# Isolated integration checks; package tools are mocked, no packages are installed.
# Usage: bash tests/install-uninstall.sh [packages|lifecycle|full|colors]
# Without an argument all scenarios run at once, each in its own home directory.
set -Eeuo pipefail
repo_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)

if (( $# == 0 )); then
    pids=()
    for scenario in packages lifecycle full colors; do
        bash "${BASH_SOURCE[0]}" "$scenario" &
        pids+=("$!")
    done
    failed=0
    for pid in "${pids[@]}"; do wait "$pid" || failed=1; done
    (( failed )) && { printf 'FAILED\n'; exit 1; }
    printf 'All scenarios passed.\n'
    exit 0
fi

scenario=$1
test_root=$(mktemp -d)
test_root=$(cd -- "$test_root" && pwd -P)
trap 'printf "FAIL: %s, line %s. Artifacts: %s\n" "$scenario" "$LINENO" "$test_root"' ERR
export HOME="$test_root/home with spaces"
export XDG_CONFIG_HOME="$HOME/.config"
export XDG_DATA_HOME="$HOME/.local/share"
export PACKAGE_LOG="$test_root/packages.log"
mkdir -p "$HOME" "$test_root/bin"
export PATH="$test_root/bin:$PATH"

# Permit exercising file operations through Git Bash on Windows as well.
printf '#!/usr/bin/env bash\nprintf "Linux\\n"\n' > "$test_root/bin/uname"
for command in sudo pacman yay paru fc-cache papirus-folders; do
    cat > "$test_root/bin/$command" <<'EOF'
#!/usr/bin/env bash
printf '%s %s\n' "${0##*/}" "$*" >> "$PACKAGE_LOG"
exit "${FAKE_PACKAGE_FAIL:-0}"
EOF
done
# Pretend no XFCE processes run, and never signal real ones.
for command in pgrep pkill; do printf '#!/usr/bin/env bash\nexit 1\n' > "$test_root/bin/$command"; done
# Pretend to clone, and pretend the login shell is bash.
cat > "$test_root/bin/git" <<'EOF'
#!/usr/bin/env bash
printf 'git %s\n' "$*" >> "$PACKAGE_LOG"
if [[ $1 == clone ]]; then mkdir -p -- "${@: -1}"; fi
EOF
printf '#!/usr/bin/env bash\nprintf "user:x:1000:1000::/home/user:/bin/bash\\n"\n' > "$test_root/bin/getent"
chmod +x "$test_root/bin/"*

xfwm=.config/xfce4/xfconf/xfce-perchannel-xml/xfwm4.xml
theme=.local/share/themes/Crimson-Rose
latest_record() {
    local manifest result=
    for manifest in "$HOME/.local/state/xfce-dotfiles/backups/"*/manifest; do
        if [[ -f $manifest ]]; then result=${manifest%/manifest}; fi
    done
    printf '%s' "$result"
}

case $scenario in
packages)
    export FAKE_PACKAGE_FAIL=1
    if bash "$repo_dir/install.sh" > "$test_root/failure.log" 2>&1; then
        printf 'FAIL: package failure should stop installation\n'; exit 1
    fi
    [[ ! -e $HOME/$xfwm ]]
    unset FAKE_PACKAGE_FAIL
    bash "$repo_dir/install.sh" --packages-only > "$test_root/packages-only.log"
    grep -q 'yay -Syu --needed xorg-server' "$PACKAGE_LOG"
    grep -q 'papirus-folders -C red' "$PACKAGE_LOG"
    [[ ! -e $HOME/$xfwm ]]
    for path in plugins/zsh-{autosuggestions,syntax-highlighting,completions} themes/powerlevel10k; do
        grep -q "git clone .*/${path#*/}.git $HOME/.oh-my-zsh/custom/$path\$" "$PACKAGE_LOG"
    done
    grep -q 'sudo chsh -s /usr/bin/zsh' "$PACKAGE_LOG"
    # Hide yay from the installer, including a real one installed on this machine.
    mv "$test_root/bin/yay" "$test_root/yay"
    command() { if [[ $* == '-v yay' ]]; then return 1; fi; builtin command "$@"; }
    export -f command
    bash "$repo_dir/install.sh" --packages-only > "$test_root/paru.log"
    unset -f command
    grep -q 'paru -Syu --needed xorg-server' "$PACKAGE_LOG"
    # The second run found everything already cloned.
    [[ $(grep -c '^git clone' "$PACKAGE_LOG") == 5 && ! -e $HOME/.zshrc ]]
    printf 'PASS: package failure stops file changes; yay/paru use full upgrade; zsh plugins are cloned once\n'

    if bash "$repo_dir/install.sh" --configs-only --packages-only > "$test_root/options.log" 2>&1; then
        printf 'FAIL: conflicting options accepted\n'; exit 1
    fi
    if bash "$repo_dir/uninstall.sh" --backup > "$test_root/options.log" 2>&1; then
        printf 'FAIL: missing backup path accepted\n'; exit 1
    fi
    printf 'PASS: rejects invalid options\n'
    # Installing over a running session must be refused.
    printf '#!/usr/bin/env bash\nexit 0\n' > "$test_root/bin/pgrep"
    if bash "$repo_dir/install.sh" --configs-only > "$test_root/running.log" 2>&1; then
        printf 'FAIL: installed while XFCE was running\n'; exit 1
    fi
    [[ ! -e $HOME/.config ]]
    printf 'PASS: refuses to install while XFCE is running\n'
    ;;
lifecycle)
    # The per-file logic is the same for every file, so leave out most theme assets.
    repo="$test_root/repo"
    mkdir -p "$repo/$theme"
    cp -r "$repo_dir/".{config,xinitrc,xprofile,zshrc} "$repo_dir/"{install.sh,uninstall.sh,packages.txt,easyeffects-presets} "$repo/"
    mkdir "$repo/wallpapers"
    printf 'default\n' > "$repo/wallpapers/default.png"
    printf 'second\n' > "$repo/wallpapers/second one.jpg"
    cp -r "$repo_dir/.local/share/fonts" "$repo/.local/share/"
    cp "$repo_dir/$theme/index.theme" "$repo/$theme/"

    bash "$repo/install.sh" --configs-only --dry-run > "$test_root/dry.log"
    [[ ! -e $HOME/.config && ! -e $HOME/.local && ! -e $PACKAGE_LOG ]]
    printf 'PASS: dry run leaves home untouched\n'

    mkdir -p "$HOME/.config/kitty"
    printf 'original config\n' > "$HOME/.config/kitty/kitty.conf"
    printf 'unrelated config\n' > "$HOME/.config/kitty/keep-me"
    mkdir -p "$HOME/Pictures/Wallpapers"
    printf 'mine\n' > "$HOME/Pictures/Wallpapers/mine.png"
    bash "$repo/install.sh" --configs-only > "$test_root/install.log"
    record=$(latest_record)
    [[ -n $record && -f $record/files/.config/kitty/kitty.conf ]]
    cmp "$repo/.config/kitty/kitty.conf" "$HOME/.config/kitty/kitty.conf"
    cmp "$repo/wallpapers/second one.jpg" "$HOME/Pictures/Wallpapers/second one.jpg"
    printf 'PASS: backs up conflicting files\n'

    bash "$repo/install.sh" --configs-only > "$test_root/install.log"
    [[ $(latest_record) == "$record" ]]
    bash "$repo/uninstall.sh" --dry-run > "$test_root/uninstall.log"
    [[ -f $HOME/$xfwm && -f $record/manifest ]]
    printf 'PASS: repeated install is unchanged and uninstall dry run makes no changes\n'

    printf 'my local edits\n' > "$HOME/.config/kitty/kitty.conf"
    printf 'rewritten by xfce\n' > "$HOME/$xfwm"
    bash "$repo/uninstall.sh" > "$test_root/uninstall.log"
    [[ $(cat "$HOME/.config/kitty/kitty.conf") == 'my local edits' ]]
    [[ -f $record/manifest && ! -e $HOME/$xfwm && ! -e $HOME/.xinitrc ]]
    grep -q 'rewritten by xfce' "$record/modified/$xfwm"
    rm -- "$HOME/.config/kitty/kitty.conf"
    bash "$repo/uninstall.sh" > "$test_root/uninstall.log"
    [[ $(cat "$HOME/.config/kitty/kitty.conf") == 'original config' ]]
    [[ -f $HOME/.config/kitty/keep-me && -f $record/manifest.uninstalled ]]
    [[ $(ls "$HOME/Pictures/Wallpapers") == mine.png ]]
    [[ -f $record/files/.config/kitty/kitty.conf ]]
    bash "$repo/uninstall.sh" > "$test_root/uninstall.log"
    grep -q 'No recorded installation' "$test_root/uninstall.log"
    printf 'PASS: protects edits, retries, restores originals and keeps unrelated files\n'
    ;;
full)
    bash "$repo_dir/install.sh" --configs-only > "$test_root/install.log"
    diff -r "$repo_dir/$theme" "$HOME/$theme"
    diff -r "$repo_dir/.config/xfce4" "$HOME/.config/xfce4"
    diff -r "$repo_dir/wallpapers" "$HOME/Pictures/Wallpapers"
    # The scripts must point at the wallpaper that was installed.
    [[ $(grep -l 'Pictures/Wallpapers/default.png' "$HOME/.config/xfce4/scripts/"{colors,session-setup}.sh | wc -l) == 2 ]]
    [[ -x $HOME/.config/xfce4/scripts/panel-status.sh && -x $HOME/.config/rofi/powermenu/powermenu.sh ]]
    [[ -f $HOME/.xinitrc && -f $HOME/.xprofile && -f $HOME/.zshrc && -d $HOME/Pictures && ! -e $HOME/.git ]]
    printf 'PASS: full install copies the theme, XFCE settings and session files\n'
    ;;
colors)
    # Settings live in plain files here, so the real session is never changed.
    export SETTINGS="$test_root/settings"
    mkdir -p "$SETTINGS"
    cat > "$test_root/bin/xfconf-query" <<'EOF'
#!/usr/bin/env bash
channel='' property='' value='' list=false
while (( $# )); do
    case $1 in
        -c) channel=$2; shift ;;
        -p) property=$2; shift ;;
        -s) value=$2; shift ;;
        -t) shift ;;
        -l) list=true ;;
    esac
    shift
done
file="$SETTINGS/$channel${property//\//@}"
if "$list"; then echo /backdrop/screen0/monitorX/workspace0/last-image
elif [[ -n $value ]]; then printf '%s\n' "$value" > "$file"
else cat "$file" 2>/dev/null; fi
EOF
    cat > "$test_root/bin/matugen" <<'EOF'
#!/usr/bin/env bash
[[ $2 != *broken* ]] || exit 1
for mode in dark light; do
    sed 's/{{colors\.[a-z_.]*}}/3366CC/' "$HOME/.config/xfce4/colors/wallpaper-$mode.palette" \
        > "$HOME/.local/state/xfce-dotfiles/colors/wallpaper-$mode.palette"
done
EOF
    printf '#!/usr/bin/env bash\nexit 1\n' > "$test_root/bin/gsettings"
    chmod +x "$test_root/bin/"*
    bash "$repo_dir/install.sh" --configs-only > "$test_root/install.log"
    colors="$HOME/.config/xfce4/scripts/colors.sh"
    state="$HOME/.local/state/xfce-dotfiles/colors"
    image="$SETTINGS/xfce4-desktop@backdrop@screen0@monitorX@workspace0@last-image"
    gtk="$SETTINGS/xsettings@Net@ThemeName"
    border="$SETTINGS/xfwm4@general@theme"
    printf 'Crimson-Rose\n' | tee "$gtk" > "$border"
    printf 'picture\n' > "$HOME/my picture.png"
    printf 'x\n' > "$HOME/broken.png"

    # Every name that a template uses must exist in every palette.
    names=$(cat "$HOME/.config/xfce4/colors/templates/"* | grep -oE '\{\{[a-z_]+' | tr -d '{' | sort -u | grep -vxE 'opacity|panel_background|panel_text|icon_theme')
    for palette in "$HOME/.config/xfce4/colors/"*.palette; do
        for name in $names; do grep -q "^$name " "$palette"; done
    done
    printf '%s\n' "$HOME/Pictures/Wallpapers/default.png" > "$image"
    bash "$colors" apply
    [[ $(cat "$gtk") == Crimson-Rose && ! -e $state/kitty.conf ]]
    printf 'PASS: the bundled wallpaper keeps the default colours\n'

    printf '%s\n' "$HOME/my picture.png" > "$image"
    bash "$colors" apply
    [[ $(cat "$gtk") == Crimson-Auto-1 && $(cat "$border") == Crimson-Auto-1 ]]
    grep -q 'cr_accent #3366CC' "$HOME/.local/share/themes/Crimson-Auto-1/gtk-3.0/gtk.css"
    bash "$HOME/.config/xfce4/scripts/panel-status.sh" mode | grep -q 'colors.sh" toggle'
    # An icon theme left over from an earlier wallpaper, and one of the user's own
    mkdir -p "$HOME/.local/share/icons/"Papirus-Dark-{teal,mine}-auto
    : > "$HOME/.local/share/icons/Papirus-Dark-teal-auto/.made-by-xfce-dotfiles"
    bash "$colors" toggle
    [[ ! -e $HOME/.local/share/icons/Papirus-Dark-teal-auto && -d $HOME/.local/share/icons/Papirus-Dark-mine-auto ]]
    [[ $(cat "$gtk") == Crimson-Auto-2 ]]
    grep -q 'mode light' "$state/settings"
    grep -q 'background_opacity 0.88' "$state/kitty.conf"
    grep -q 'cr_panel alpha(@cr_low, 0.94)' "$HOME/.local/share/themes/Crimson-Auto-2/gtk-3.0/gtk.css"
    if cat "$HOME/.local/share/themes/Crimson-Auto-2/gtk-"*/gtk.css "$HOME/.local/share/plank/themes/Crimson-Auto-2/dock.theme" \
        "$HOME/.local/share/themes/Crimson-Auto-2/xfwm4/themerc" "$state/kitty.conf" "$state/rofi.rasi" | grep '{{\|@DIR@'; then
        printf 'FAIL: unfilled template\n'; exit 1
    fi
    # Folder aliases must follow too, where Papirus is installed.
    if [[ -e /usr/share/icons/Papirus/48x48/places/folder-publicshare.svg ]]; then
        folder=$(readlink -f "$HOME/.local/share/icons/Papirus-Light-blue-auto/48x48/places/folder-publicshare.svg")
        [[ ${folder##*/} == folder-blue-* ]]
        grep -q 'icon-theme: "Papirus-Light-blue-auto"' "$state/rofi.rasi"
    fi
    printf 'PASS: another wallpaper and light mode generate new themes\n'

    printf 'Adwaita\n' > "$gtk"
    bash "$colors" dark
    [[ $(cat "$gtk") == Adwaita ]]
    printf 'Crimson-Rose\n' > "$gtk"
    printf '%s\n' "$HOME/broken.png" > "$image"
    bash "$colors" apply 2> "$test_root/broken.log"
    [[ $(cat "$gtk") == Crimson-Rose && ! -e $state/kitty.conf ]]
    printf 'PASS: keeps a theme the user picked; an unreadable wallpaper falls back to crimson\n'

    mkdir -p "$HOME/.local/share/icons/Papirus-mine-auto"
    bash "$repo_dir/uninstall.sh" > "$test_root/uninstall.log"
    [[ ! -e $state && ! -e $HOME/.local/share/themes/Crimson-Auto-1 && ! -e $HOME/.local/share/themes/Crimson-Auto-2 ]]
    [[ ! -e $HOME/.local/share/plank/themes/Crimson-Auto-1 && -d $HOME/.local/share/icons/Papirus-mine-auto ]]
    printf 'PASS: uninstall removes the generated themes and nothing else\n'
    ;;
*) printf 'Unknown scenario: %s\n' "$scenario" >&2; exit 1 ;;
esac
