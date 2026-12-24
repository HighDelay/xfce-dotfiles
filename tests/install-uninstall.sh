#!/usr/bin/env bash
# Isolated integration checks; package tools are mocked, no packages are installed.
# Usage: bash tests/install-uninstall.sh [packages|lifecycle|full]
# Without an argument all scenarios run at once, each in its own home directory.
set -Eeuo pipefail
repo_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)

if (( $# == 0 )); then
    pids=()
    for scenario in packages lifecycle full; do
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
theme=.local/share/themes/Orchis-Red-Dark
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
    cp -r "$repo_dir/".{config,xinitrc,xprofile,zshrc} "$repo_dir/"{install.sh,uninstall.sh,packages.txt,wallpaper.png,easyeffects-presets} "$repo/"
    cp -r "$repo_dir/.local/share/fonts" "$repo/.local/share/"
    cp "$repo_dir/$theme/index.theme" "$repo/$theme/"

    bash "$repo/install.sh" --configs-only --dry-run > "$test_root/dry.log"
    [[ ! -e $HOME/.config && ! -e $HOME/.local && ! -e $PACKAGE_LOG ]]
    printf 'PASS: dry run leaves home untouched\n'

    mkdir -p "$HOME/.config/kitty"
    printf 'original config\n' > "$HOME/.config/kitty/kitty.conf"
    printf 'unrelated config\n' > "$HOME/.config/kitty/keep-me"
    bash "$repo/install.sh" --configs-only > "$test_root/install.log"
    record=$(latest_record)
    [[ -n $record && -f $record/files/.config/kitty/kitty.conf ]]
    cmp "$repo/.config/kitty/kitty.conf" "$HOME/.config/kitty/kitty.conf"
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
    [[ -f $record/files/.config/kitty/kitty.conf ]]
    bash "$repo/uninstall.sh" > "$test_root/uninstall.log"
    grep -q 'No recorded installation' "$test_root/uninstall.log"
    printf 'PASS: protects edits, retries, restores originals and keeps unrelated files\n'
    ;;
full)
    bash "$repo_dir/install.sh" --configs-only > "$test_root/install.log"
    diff -r "$repo_dir/$theme" "$HOME/$theme"
    diff -r "$repo_dir/.config/xfce4" "$HOME/.config/xfce4" --exclude=wallpaper.png
    cmp "$repo_dir/wallpaper.png" "$HOME/.config/xfce4/wallpaper.png"
    [[ -x $HOME/.config/xfce4/scripts/panel-status.sh && -x $HOME/.config/rofi/powermenu/powermenu.sh ]]
    [[ -f $HOME/.xinitrc && -f $HOME/.xprofile && -f $HOME/.zshrc && -d $HOME/Pictures && ! -e $HOME/.git ]]
    printf 'PASS: full install copies the theme, XFCE settings and session files\n'
    ;;
*) printf 'Unknown scenario: %s\n' "$scenario" >&2; exit 1 ;;
esac
