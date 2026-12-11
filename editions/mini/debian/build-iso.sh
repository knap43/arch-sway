#!/usr/bin/env bash
# build-iso.sh: the mini edition's Debian ISO. Debian 13's official netinst
# image, with our answers (preseed.cfg, in its initrd) and setup.sh on it: the
# text installer asks only what's yours to decide (language, keyboard, Wi-Fi,
# the computer's name, your user, timezone, disk) and sets up the mini
# desktop at the end by itself. Installing needs the internet.
#
#   editions/mini/debian/build-iso.sh          -> out/mbp-mini-debian-<version>-amd64.iso
#
# Needs xorriso, cpio and gpg; no root. The netinst is downloaded into
# cache/debian and checked against Debian's signed checksums (the signature
# against the Debian CD signing key, by its fingerprint). DEBIAN_ISO=FILE uses
# a netinst you have already (it's checked the same way when its name is
# Debian's).
set -euo pipefail

HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
REPO_DIR=$(cd "$HERE/../../.." && pwd)
CACHE=$REPO_DIR/cache/debian
OUT=$REPO_DIR/out
MIRROR=https://cdimage.debian.org/debian-cd/current/amd64/iso-cd
CD_KEY=DF9B9C49EAA9298432589D76DA87E80D6294BE9B      # Debian CD signing key

die() { echo "!! $*" >&2; exit 1; }
say() { echo ":: $*"; }
for t in xorriso cpio gpg gzip md5sum; do
    command -v $t >/dev/null || die "$t is missing (Arch: sudo pacman -S libisoburn cpio gnupg)"
done

WORK=$(mktemp -d -p "${TMPDIR:-/var/tmp}" mbp-debian-iso.XXXXXX)
trap 'rm -rf "$WORK"' EXIT
mkdir -p "$CACHE" "$OUT"

# ---- The netinst, verified ----------------------------------------------------
say "Fetching Debian's checksums and their signature"
curl -fsSL -o "$CACHE/SHA256SUMS" "$MIRROR/SHA256SUMS"
curl -fsSL -o "$CACHE/SHA256SUMS.sign" "$MIRROR/SHA256SUMS.sign"
export GNUPGHOME=$WORK/gnupg
install -d -m 700 "$GNUPGHOME"
gpg -q --keyserver hkps://keyring.debian.org --recv-keys "$CD_KEY" 2>/dev/null \
    || die "Couldn't fetch the Debian CD signing key from keyring.debian.org."
gpg -q --status-fd 1 --verify "$CACHE/SHA256SUMS.sign" "$CACHE/SHA256SUMS" 2>/dev/null \
    | grep -q "^\[GNUPG:\] VALIDSIG $CD_KEY " || die "Debian's checksums are not signed by the Debian CD key."

ISO=${DEBIAN_ISO-}
if [[ -z $ISO ]]; then
    name=$(awk '$2 ~ /^debian-[0-9.]+-amd64-netinst\.iso$/ {print $2}' "$CACHE/SHA256SUMS")
    [[ $name == debian-13.* ]] || die "Debian's current release is no longer 13 (${name:-none}); setup.sh is for 13."
    ISO=$CACHE/$name
    if ! grep " $name\$" "$CACHE/SHA256SUMS" | (cd "$CACHE" && sha256sum -c --quiet - 2>/dev/null); then
        say "Downloading $name"
        rm -f "$CACHE"/debian-*-amd64-netinst.iso                        # older releases
        curl -fL --no-progress-meter -o "$ISO.part" "$MIRROR/$name" && mv "$ISO.part" "$ISO"
        grep " $name\$" "$CACHE/SHA256SUMS" | (cd "$CACHE" && sha256sum -c --quiet -) \
            || die "$name doesn't match Debian's checksum."
    fi
elif grep -q " ${ISO##*/}\$" "$CACHE/SHA256SUMS"; then
    sum=$(awk -v n="${ISO##*/}" '$2 == n {print $1}' "$CACHE/SHA256SUMS")
    echo "$sum  $ISO" | sha256sum -c --quiet - || die "$ISO doesn't match Debian's checksum."
fi
[[ -f $ISO ]] || die "No netinst image: $ISO"
version=$(basename "$ISO" | sed -E 's/^debian-([0-9.]+)-amd64-netinst\.iso$/\1/')
say "Using $(basename "$ISO")"

# ---- Our files ------------------------------------------------------------------
x() { xorriso -osirrox on -indev "$ISO" -extract "$1" "$2" 2>/dev/null; chmod u+w "$2"; }
x /install.amd/initrd.gz "$WORK/initrd.gz"
x /md5sum.txt "$WORK/md5sum.txt"

# The answers, appended to the text installer's initrd: found there before
# anything is asked, whatever the stick is booted with (Ventoy included)
say "Adding the answers (preseed.cfg) to the installer"
mkdir "$WORK/pre"
cp "$HERE/preseed.cfg" "$WORK/pre/preseed.cfg"
gunzip "$WORK/initrd.gz"
(cd "$WORK/pre" && echo preseed.cfg | cpio -H newc -o -A -R 0:0 -F "$WORK/initrd" 2>/dev/null)
gzip -9n "$WORK/initrd"

# setup.sh and the package list it installs, for the installer's last step
mkdir "$WORK/mbp"
install -m 755 "$HERE/setup.sh" "$WORK/mbp/setup.sh"
install -m 644 "$HERE/packages" "$WORK/mbp/packages"
git -C "$REPO_DIR" rev-parse --short HEAD > "$WORK/mbp/version" 2>/dev/null || date -u +%F > "$WORK/mbp/version"

# The boot menus: the text installer only, chosen by itself after 3 seconds
title="mbp-mini: Debian $version + sway"
cat > "$WORK/isolinux.cfg" <<EOF
# mbp-mini (build-iso.sh): the text installer, with our answers (in its initrd)
path
default install
prompt 1
timeout 30
display boot.msg
label install
	kernel /install.amd/vmlinuz
	append vga=788 initrd=/install.amd/initrd.gz --- quiet
EOF
printf '\n  %s\n\n  Installing in 3 seconds (Enter: now).\n\n' "$title" > "$WORK/boot.msg"
cat > "$WORK/grub.cfg" <<EOF
# mbp-mini (build-iso.sh): the text installer, with our answers (in its initrd)
set default=0
set timeout=3
menuentry '$title: install' {
    linux    /install.amd/vmlinuz vga=788 --- quiet
    initrd   /install.amd/initrd.gz
}
EOF

# The image's checksum list (the installer's "Check the CD" uses it)
md5() { echo "$(md5sum < "$1" | cut -d' ' -f1)  ./$2"; }
{
    grep -vE '  \./(install\.amd/initrd\.gz|isolinux/isolinux\.cfg|boot/grub/grub\.cfg|mbp/.*)$' "$WORK/md5sum.txt"
    md5 "$WORK/initrd.gz" install.amd/initrd.gz
    md5 "$WORK/isolinux.cfg" isolinux/isolinux.cfg
    md5 "$WORK/boot.msg" isolinux/boot.msg
    md5 "$WORK/grub.cfg" boot/grub/grub.cfg
    for f in setup.sh packages version; do md5 "$WORK/mbp/$f" "mbp/$f"; done
} > "$WORK/md5sum.new"

# ---- The image ------------------------------------------------------------------
# The netinst's boot records (BIOS and UEFI, hybrid for USB sticks) replayed
# onto the new image, with our files in place of or beside Debian's
RESULT=$OUT/mbp-mini-debian-$version-amd64.iso
say "Writing $(basename "$RESULT")"
rm -f "$RESULT"
xorriso -indev "$ISO" -outdev "$RESULT" -boot_image any replay \
    -volid "MBP_MINI_DEBIAN" \
    -map "$WORK/initrd.gz" /install.amd/initrd.gz \
    -map "$WORK/isolinux.cfg" /isolinux/isolinux.cfg \
    -map "$WORK/boot.msg" /isolinux/boot.msg \
    -map "$WORK/grub.cfg" /boot/grub/grub.cfg \
    -map "$WORK/mbp" /mbp \
    -map "$WORK/md5sum.new" /md5sum.txt > "$WORK/xorriso.log" 2>&1 \
    || { tail -20 "$WORK/xorriso.log" >&2; die "xorriso couldn't write the image."; }
echo
say "Done: $RESULT ($(du -h "$RESULT" | cut -f1))"
echo "   Write it to a USB stick (dd, or copy it onto a Ventoy stick) and boot from it."
