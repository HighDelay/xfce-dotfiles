#!/usr/bin/env bash
set -Eeuo pipefail

repo_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)
dry_run=false
packages=true
configs=true
backup_dir=

usage() {
    cat <<'EOF'
Usage: bash install.sh [--dry-run] [--configs-only | --packages-only]

Install the XFCE dotfiles and packages on Arch Linux / Arch-based systems.
Run as your normal user; package installation uses sudo when needed.

  --dry-run        Print planned commands and file changes without writing anything
  --configs-only   Copy configs, theme, fonts, wallpapers and EasyEffects preset only
  --packages-only  Install packages and oh-my-zsh only (includes a full system upgrade)
  -h, --help       Show this help

Changes are recorded in ~/.local/state/xfce-dotfiles/backups/<unique-dir>/.
Use uninstall.sh to remove installed files and restore their previous versions.
Package-manager prompts remain interactive. If yay/paru is absent, build yay.
EOF
}

die() { printf 'Error: %s\n' "$*" >&2; exit 1; }
run() {
    if "$dry_run"; then
        printf '  '; printf '%q ' "$@"; printf '\n'
    else
        "$@"
    fi
}

for arg in "$@"; do
    case "$arg" in
        --dry-run) dry_run=true ;;
        --configs-only) packages=false ;;
        --packages-only) configs=false ;;
        -h|--help) usage; exit 0 ;;
        *) die "Unknown option: $arg (see --help)" ;;
    esac
done
"$packages" || "$configs" || die 'Choose only one of --configs-only and --packages-only.'
[[ $(uname -s) == Linux ]] || die 'This installer must run on Linux.'
(( EUID != 0 )) || die 'Run as your normal user, without sudo.'
[[ ${HOME:-} == /* && $HOME != / && -d $HOME ]] || die 'HOME must be an existing absolute directory.'

trap 'printf "Installation stopped at line %s. Existing backups: %s\n" "$LINENO" "${backup_dir:-none}" >&2' ERR

# These configs use explicit ~/.config and ~/.local paths throughout.
if "$configs"; then
    [[ ${XDG_CONFIG_HOME:-$HOME/.config} == "$HOME/.config" ]] || die 'These dotfiles require XDG_CONFIG_HOME to be ~/.config.'
    [[ ${XDG_DATA_HOME:-$HOME/.local/share} == "$HOME/.local/share" ]] || die 'These dotfiles require XDG_DATA_HOME to be ~/.local/share.'
fi

sources=()
targets=()
add_file() {
    sources+=("$1")
    targets+=("$2")
}

# Refuse symlinked parent directories so installation never modifies their targets.
check_parents() {
    local parent=${1%/*}
    while [[ $parent != "$HOME" ]]; do
        [[ ! -L $parent ]] || die "Parent directory is a symlink: $parent"
        [[ ! -e $parent || -d $parent ]] || die "Parent path is not a directory: $parent"
        parent=${parent%/*}
    done
}

if "$configs"; then
    while IFS= read -r -d '' source; do
        relative=${source#"$repo_dir/"}
        add_file "$source" "$HOME/$relative"
    done < <(find "$repo_dir/.config" "$repo_dir/.local/share" "$repo_dir/.xinitrc" "$repo_dir/.xprofile" "$repo_dir/.zshrc" -type f -print0)
    # default.png is the starting wallpaper, see session-setup.sh
    [[ -f $repo_dir/wallpapers/default.png ]] || die 'Missing wallpapers/default.png.'
    while IFS= read -r -d '' source; do
        add_file "$source" "$HOME/Pictures/Wallpapers/${source##*/}"
    done < <(find "$repo_dir/wallpapers" -maxdepth 1 -type f ! -name '.*' -print0)
    add_file "$repo_dir/easyeffects-presets/HighDelay's EZFx Preset.json" "$HOME/.config/easyeffects/output/HighDelay's EZFx Preset.json"
    for target in "${targets[@]}" "$HOME/Pictures/.check" "$HOME/.local/state/xfce-dotfiles/backups/.check"; do
        check_parents "$target"
    done
    for source in "${sources[@]}"; do
        [[ -f $source ]] || die "Missing source file: $source"
    done
    # A running XFCE session would overwrite the new settings at logout.
    if command -v pgrep >/dev/null && pgrep -u "$EUID" -x xfce4-session >/dev/null; then
        if "$dry_run"; then
            printf 'Note: log out of XFCE before the real install, then run it from a TTY.\n'
        else
            die 'XFCE is running. Log out and run this from a TTY, or use --packages-only.'
        fi
    fi
fi

# Existing copies are left alone, so local changes and a previous oh-my-zsh install are kept.
clone_missing() {
    if [[ -e $2 ]]; then
        printf '  Already present: %s\n' "$2"
    else
        run git clone --depth=1 "$1" "$2"
    fi
}

if "$packages"; then
    command -v pacman >/dev/null || die 'Package installation requires Arch Linux / pacman. Use --configs-only on other distributions.'
    command -v sudo >/dev/null || die 'Install and configure sudo first.'
    package_list=()
    while IFS= read -r package || [[ -n $package ]]; do
        package=${package%$'\r'}
        [[ -z $package || $package == \#* ]] && continue
        [[ $package =~ ^[a-z0-9][a-z0-9@._+-]*$ ]] || die "Invalid package name in packages.txt: $package"
        package_list+=("$package")
    done < "$repo_dir/packages.txt"
    (( ${#package_list[@]} )) || die 'packages.txt is empty.'

    helper=
    if command -v yay >/dev/null; then
        helper=yay
    elif command -v paru >/dev/null; then
        helper=paru
    fi

    if [[ -z $helper ]]; then
        printf '\nInstalling build tools and building yay from the AUR.\n'
        run sudo pacman -Syu --needed git base-devel
        if "$dry_run"; then
            printf '  Clone https://aur.archlinux.org/yay.git into a temporary directory; run makepkg -si there.\n'
        else
            # Retain the build directory for inspection if the build fails.
            build_dir=$(mktemp -d "${TMPDIR:-/tmp}/dotfiles-yay.XXXXXXXX")
            printf 'yay build directory: %s\n' "$build_dir"
            git clone https://aur.archlinux.org/yay.git "$build_dir/yay"
            (cd -- "$build_dir/yay" && makepkg -si)
            command -v yay >/dev/null || die 'yay was not installed.'
        fi
        helper=yay
    fi
    printf '\nInstalling dependencies and upgrading the system with %s.\n' "$helper"
    run "$helper" -Syu --needed "${package_list[@]}"
    printf '\nSetting Papirus folder icons to red.\n'
    run papirus-folders -C red --theme Papirus-Dark || printf 'Could not recolour folders; run papirus-folders -C red --theme Papirus-Dark later.\n'

    printf '\nSetting up zsh with oh-my-zsh, its plugins and Powerlevel10k.\n'
    omz="$HOME/.oh-my-zsh"
    clone_missing https://github.com/ohmyzsh/ohmyzsh.git "$omz"
    for plugin in zsh-autosuggestions zsh-syntax-highlighting zsh-completions; do
        clone_missing "https://github.com/zsh-users/$plugin.git" "$omz/custom/plugins/$plugin"
    done
    clone_missing https://github.com/romkatv/powerlevel10k.git "$omz/custom/themes/powerlevel10k"
    user=$(id -un)
    login_shell=$(getent passwd "$user" | cut -d: -f7)
    if [[ $login_shell != */zsh ]]; then
        run sudo chsh -s /usr/bin/zsh "$user" || printf 'Could not change the login shell; run chsh -s /usr/bin/zsh later.\n'
    fi
fi

install_file() {
    local source=$1 target=$2 relative checksum
    relative=${target#"$HOME/"}
    if [[ ! -L $target && -f $target ]] && cmp -s -- "$source" "$target"; then
        if [[ $target != *.sh || -x $target ]]; then
            return
        fi
    fi
    printf 'Install %s\n' "$target"
    if ! "$dry_run"; then
        if [[ -z $backup_dir ]]; then
            mkdir -p -- "$HOME/.local/state/xfce-dotfiles/backups"
            backup_dir=$(mktemp -d "$HOME/.local/state/xfce-dotfiles/backups/$(date +%Y%m%d-%H%M%S-%N).XXXXXXXX")
            printf 'Installation record and backups: %s\n' "$backup_dir"
        fi
        checksum=$(sha256sum < "$source")
        checksum=${checksum%% *}
    fi
    if [[ -e $target || -L $target ]]; then
        if "$dry_run"; then
            printf '  Back up existing %s\n' "$relative"
        else
            local saved="$backup_dir/files/$relative"
            mkdir -p -- "${saved%/*}"
            mv -- "$target" "$backup_dir/files/$relative"
        fi
    fi
    if ! "$dry_run"; then
        # Record before copying so an interrupted copy can still be recovered.
        printf '%s\0%s\0' "$relative" "$checksum" >> "$backup_dir/manifest"
    fi
    [[ -d ${target%/*} ]] || run mkdir -p -- "${target%/*}"
    run cp -- "$source" "$target"
    if [[ $target == *.sh ]]; then
        run chmod u+x -- "$target"
    fi
}

if "$configs"; then
    # Thunar can leave the settings daemon running outside XFCE. It restarts on demand.
    if command -v pkill >/dev/null; then
        run pkill -u "$EUID" -x xfconfd || true
    fi
    printf '\nInstalling user files.\n'
    for i in "${!sources[@]}"; do
        install_file "${sources[i]}" "${targets[i]}"
    done
    run mkdir -p -- "$HOME/Pictures"
    if command -v fc-cache >/dev/null; then
        run fc-cache -f "$HOME/.local/share/fonts"
    else
        printf 'Font cache tool unavailable; run fc-cache -f after installing fontconfig.\n'
    fi
fi

if "$dry_run"; then
    printf '\nDry run complete; no changes made.\n'
else
    printf '\nInstallation complete. Backups: %s\n' "${backup_dir:-none needed}"
    printf 'Log out, then run startx from a TTY or pick Xfce Session in your display manager.\n'
    printf 'The first terminal you open asks how the Powerlevel10k prompt should look.\n'
fi
