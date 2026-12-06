#!/usr/bin/env bash
# Builds the packages in pkgbuilds/ (Arch packages with a patch of ours) into
# a folder, and prints each built package file.
#   make.sh FOLDER              every one (build.sh, for the ISO)
#   make.sh --outdated FOLDER   only those not installed at that version (mbp-update)
# The build runs in a copy, so nothing is left behind here; makepkg installs
# what the build needs (asking for the password).
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
outdated=0
[[ ${1:-} == --outdated ]] && { outdated=1; shift; }
OUT=$(realpath -m "${1:?usage: make.sh [--outdated] FOLDER}")
mkdir -p "$OUT"

for dir in "$HERE"/*/; do
    [[ -f $dir/PKGBUILD ]] || continue
    read -r name ver < <(cd "$dir" && source ./PKGBUILD && echo "$pkgname $pkgver-$pkgrel")
    if (( outdated )) && [[ $(pacman -Q "$name" 2>/dev/null) == "$name $ver" ]]; then
        continue
    fi
    work=$(mktemp -d)
    cp -a "$dir." "$work/"
    (cd "$work" && PKGDEST="$OUT" makepkg --syncdeps --needed --noconfirm --clean) >&2
    rm -rf "$work"
    ls "$OUT/$name-$ver-"*.pkg.tar.*
done
