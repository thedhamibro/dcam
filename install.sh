#!/usr/bin/env bash
# Installs or updates dcam, a camera app for Linux: https://github.com/thedhamibro/dcam
#
#   curl -fsSL https://raw.githubusercontent.com/thedhamibro/dcam/master/install.sh | bash
#
# Arch-based systems get a small package. Everything else gets a Flatpak, installed for this user only.
# Options, after "bash -s --":  --flatpak  use the Flatpak on any system
#                               --uninstall  remove dcam. Photos and videos stay.
set -euo pipefail

app=io.github.thedhamibro.dcam
downloads=${DCAM_DOWNLOADS:-https://github.com/thedhamibro/dcam/releases/latest/download}
flathub=https://dl.flathub.org/repo/flathub.flatpakrepo
tmp=

say() { printf '\n\033[1m%s\033[0m\n' "$*"; }
fail() {
    printf '\n\033[1;31m%s\033[0m\n' "$*" >&2
    exit 1
}
have() { command -v "$1" >/dev/null 2>&1; }

fetch() {
    curl -fL --retry 3 --progress-bar -o "$tmp/$1" "$downloads/$1" || fail "The download failed. Check your internet connection and try again."
    chmod 644 "$tmp/$1"
}

# SteamOS has pacman too, but wipes what it installs with every system update.
is_arch() {
    have pacman && [ "$(. /etc/os-release && echo "${ID:-}")" != steamos ] && pacman -Si dux-qt-runtime >/dev/null 2>&1
}

# A package built against newer libraries installs fine on a system that is behind, and then does not start.
arch_works() {
    dcam version >/dev/null 2>&1 && ! LC_ALL=C ldd /usr/lib/dcam/qml/Dcam/Camera/*.so 2>&1 | grep -q 'not found'
}

install_arch() {
    say "Downloading Camera (about 3 MB)"
    fetch dcam-x86_64.pkg.tar.zst
    say "Installing it. Type your password if asked, nothing shows while you type."
    sudo pacman -U --noconfirm "$tmp/dcam-x86_64.pkg.tar.zst" || return 1
    arch_works && return
    sudo pacman -R --noconfirm dcam
    return 1
}

install_flatpak() {
    if ! have flatpak; then
        say "Installing Flatpak first. Type your password if asked, nothing shows while you type."
        if have apt-get; then
            sudo apt-get update && sudo apt-get install -y flatpak
        elif have dnf; then
            sudo dnf install -y flatpak
        elif have zypper; then
            sudo zypper --non-interactive install flatpak
        elif have pacman; then
            sudo pacman -S --needed --noconfirm flatpak
        else
            fail "Please install Flatpak first: https://flathub.org/setup. Then run this again."
        fi || fail "Flatpak could not be installed. The lines above say why."
        new_flatpak=1
    fi
    say "Downloading Camera"
    fetch dcam-x86_64.flatpak
    say "Installing it. The first time also downloads the parts it runs on, several hundred MB, so this can take a while."
    flatpak remote-add --user --if-not-exists flathub "$flathub"
    if ! LC_ALL=C flatpak install --user --noninteractive --or-update "$tmp/dcam-x86_64.flatpak" 2>&1 | tee "$tmp/log"; then
        # Flatpak calls it an error when this exact version is there already.
        grep -q 'already installed' "$tmp/log" || fail "The install failed. The lines above say why."
        say "You already have the newest version."
    fi
}

uninstall() {
    local found=
    if have pacman && pacman -Qq dcam >/dev/null 2>&1; then
        found=1
        sudo pacman -R --noconfirm dcam
    fi
    if have flatpak && flatpak info --user "$app" >/dev/null 2>&1; then
        found=1
        flatpak uninstall --user --noninteractive "$app"
    fi
    [ -n "$found" ] || fail "Camera is not installed."
    say "Camera is removed. Your photos and videos are still there."
}

main() {
    local way='' new_flatpak=
    for arg in "$@"; do
        case $arg in
        --uninstall) way=uninstall ;;
        --flatpak) way=flatpak ;;
        *) fail "Unknown option: $arg" ;;
        esac
    done

    [ "$(uname -s)" = Linux ] || fail "Camera only runs on Linux."
    [ "$(id -u)" != 0 ] || fail "Run this as your normal user, without sudo. It asks for your password when it needs it."
    if [ "$way" = uninstall ]; then
        uninstall
        return
    fi
    [ "$(uname -m)" = x86_64 ] || fail "Camera is only built for 64-bit Intel and AMD computers, and this one is $(uname -m)."

    tmp=$(mktemp -d)
    trap 'rm -rf "$tmp"' EXIT

    if [ -z "$way" ] && is_arch; then
        if install_arch; then
            say "Done. Open Camera from your app menu, or run: dcam"
            return
        fi
        say "The small package does not fit this system, probably because it has updates waiting. Using the Flatpak instead."
    fi
    install_flatpak
    if [ -n "$new_flatpak" ]; then
        say "Done. Log out and back in once, then open Camera from your app menu."
    else
        say "Done. Open Camera from your app menu."
    fi
    echo "Or start it now: flatpak run $app"
}

# Everything runs from here, so a download that breaks off halfway does nothing.
main "$@"
