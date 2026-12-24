#!/usr/bin/env bash
# Installs the Mango desktop on a Mac with Apple Silicon that already runs
# Arch Linux ARM with Asahi's kernel (Asahi ALARM, asahi-alarm.org).
#
#   ./install-arm.sh
#
# Run it as your own user, one that may use sudo (README, "Apple Silicon").
# Unlike mbp-install, it works on the running system: it never touches
# partitions, the kernel, the initramfs or the boot loader. It installs what
# the desktop's files are prepared with, and Zen, then leaves the rest to
# mbp-update, which keeps the system up to date afterwards too. If it stops
# half-way (the connection, say), run it again.
# MBP_REPO= and MBP_BRANCH= install from another fork or branch.
set -euo pipefail

HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
SHARE=/usr/local/share/mbp
ZEN_APP=${ZEN_APP:-app.zen_browser.zen}

die()  { printf '\e[31m!! %s\e[0m\n' "$*" >&2; exit 1; }
info() { printf '\e[34m::\e[0m %s\n' "$*"; }
warn() { printf '\e[33m!!\e[0m %s\n' "$*" >&2; }

# ---- Is this the right machine? -----------------------------------------------
[[ $(uname -m) == aarch64 ]] || die "This is for Apple Silicon. On a PC or an Intel Mac, install from the ISO (README)."
command -v pacman >/dev/null || die "This needs Arch Linux ARM: there is no pacman here."
grep -qa 'apple,' /proc/device-tree/compatible 2>/dev/null || die "This isn't an Apple Silicon Mac."
(( EUID != 0 )) || die "Run this as your own user, not as root (README, \"Apple Silicon\", shows how to make one)."
command -v sudo >/dev/null || die "sudo is missing. As root: pacman -S sudo"
grep -q '^\[asahi-alarm\]' /etc/pacman.conf \
    || die "pacman has no [asahi-alarm] repository, which the sound and graphics packages come from: see github.com/asahi-alarm/asahi-alarm"
curl -fsS --max-time 15 -o /dev/null https://github.com || die "No internet. Connect with nmtui."

if [[ -L /etc/systemd/system/display-manager.service ]]; then
    warn "A login screen ($(basename "$(readlink /etc/systemd/system/display-manager.service)")) is enabled. This desktop starts from the"
    warn "console on tty1 instead; to use it, turn the login screen off: sudo systemctl disable display-manager"
fi

echo
echo "This installs the Mango desktop for $USER on this system, with a full system upgrade."
echo "Disks, the kernel and the boot loader are left alone, and so are configs you already have."
read -rp "Continue? [Y/n] " ans
[[ ${ans,,} == "" || ${ans,,} == y* ]] || exit 0
sudo -v || die "This needs your password; $USER must be allowed to use sudo."

# ---- What preparing the files needs -------------------------------------------
info "Installing the tools"
sudo pacman -Syu --needed base-devel git python flatpak desktop-file-utils shared-mime-info fish

# ---- Zen, before its extensions are set up ------------------------------------
info "Installing Zen Browser from Flathub"
if ! { sudo flatpak --system remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo \
       && sudo flatpak --system install -y --noninteractive --or-update flathub "$ZEN_APP"; }; then
    warn "Couldn't install Zen; going on without it. Later: flatpak install flathub $ZEN_APP, then mbp-update --force"
fi

# ---- The desktop: the same steps as an update ----------------------------------
sudo install -d "$SHARE"
echo mango | sudo tee "$SHARE/flavour" >/dev/null
# No earlier list here, so nothing counts as dropped from it
[[ -f $SHARE/packages.system ]] || sudo install -m 644 /dev/null "$SHARE/packages.system"
bash "$HERE/overlay/usr/local/bin/mbp-update" --force --yes

# ---- System settings mbp-install would have made ------------------------------
info "Configuring the system"
if ! grep -qsiE '^LANG=.*utf-?8' /etc/locale.conf; then
    sudo sed -i 's/^#\(en_US.UTF-8 UTF-8\)/\1/' /etc/locale.gen
    sudo locale-gen
    echo "LANG=en_US.UTF-8" | sudo tee /etc/locale.conf >/dev/null
fi
# Compressed swap in memory, unless the system has swap of some kind already
if [[ ! -f /etc/systemd/zram-generator.conf && -z $(swapon --show --noheadings) ]]; then
    sudo tee /etc/systemd/zram-generator.conf >/dev/null <<'EOF'
[zram0]
zram-size = min(ram / 2, 4096)
compression-algorithm = zstd
EOF
fi
sudo systemctl enable NetworkManager bluetooth tlp fstrim.timer systemd-timesyncd
sudo systemctl mask systemd-rfkill.service systemd-rfkill.socket     # TLP's job
[[ $(getent passwd "$USER" | cut -d: -f7) == /usr/bin/fish ]] || sudo usermod -s /usr/bin/fish "$USER"

echo
info "Done. Reboot (sudo reboot) and log in as $USER on the console: the desktop starts by itself."
