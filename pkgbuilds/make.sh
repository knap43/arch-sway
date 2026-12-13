#!/usr/bin/env bash
# Builds the packages in pkgbuilds/ (Arch packages with a patch of ours) into
# a folder, and prints each built package file.
#   make.sh FOLDER              every one (build.sh, for the ISO)
#   make.sh --outdated FOLDER   only those not installed at that version (mbp-update)
#   --for LIST (before FOLDER)  only those replacing a package in LIST, a file
#                               of package names: mangowm-mbp only for Mango
# The build runs in a copy, so nothing is left behind here; makepkg installs
# what the build needs (asking for the password). Downloaded sources are kept
# in ~/.cache/mbp-pkgbuilds, so a rebuild needs no download.
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
outdated=0 for=
while [[ ${1:-} == --* ]]; do
    case $1 in
        --outdated) outdated=1; shift ;;
        --for) for=$2; shift 2 ;;
        *) echo "make.sh: unknown option $1" >&2; exit 2 ;;
    esac
done
[[ -n $for ]] && mapfile -t wanted < "$for"
OUT=$(realpath -m "${1:?usage: make.sh [--outdated] [--for LIST] FOLDER}")
mkdir -p "$OUT"
export SRCDEST=${SRCDEST:-${XDG_CACHE_HOME:-$HOME/.cache}/mbp-pkgbuilds}
mkdir -p "$SRCDEST"

for dir in "$HERE"/*/; do
    [[ -f $dir/PKGBUILD ]] || continue
    read -r name ver replaces < <(cd "$dir" && source ./PKGBUILD && echo "$pkgname $pkgver-$pkgrel ${conflicts[0]}")
    if [[ -n $for ]] && ! printf '%s\n' "${wanted[@]}" | grep -qxF -- "$replaces"; then
        continue
    fi
    if (( outdated )) && [[ $(pacman -Q "$name" 2>/dev/null) == "$name $ver" ]]; then
        continue
    fi
    work=$(mktemp -d)
    cp -a "$dir." "$work/"
    (cd "$work" && PKGDEST="$OUT" makepkg --syncdeps --needed --noconfirm --clean) >&2
    rm -rf "$work"
    ls "$OUT/$name-$ver-"*.pkg.tar.*
done
