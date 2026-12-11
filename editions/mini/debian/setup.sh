#!/usr/bin/env bash
# setup.sh: makes a fresh Debian 13 (trixie) install into the mini edition:
# sway with the same keys, look, Settings, scripts and bundled apps as the
# Arch ISO's mini, plus zram, earlyoom and automatic security updates.
#
# First install Debian from the netinst image, choosing only "standard system
# utilities" (no desktop) in the software step. Then, logged in on the console:
#
#   su -
#   wget https://raw.githubusercontent.com/knap43/arch-sway/main/editions/mini/debian/setup.sh
#   bash setup.sh [USER]       # USER: the one to set up; default: the first one
#
# It needs the internet (~600 MB of packages, LibreWolf and Tether), and can be
# run again: it only adds what's missing. Afterwards, keep it current with
# mbp-update, as on Arch. Environment: MBP_REPO=..., MBP_BRANCH=... (default main).
#
# The mini's Debian ISO (build-iso.sh) runs it by itself at the end of the
# installation, inside the new system before its first start: then nothing
# is started or reloaded, only set up for that start.
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive
export TMPDIR=/var/tmp     # /tmp is in memory; LibreWolf alone unpacks to ~300 MB

REPO=${MBP_REPO:-https://github.com/knap43/arch-sway}
BRANCH=${MBP_BRANCH:-main}

bold=$'\e[1m' green=$'\e[32m' yellow=$'\e[33m' red=$'\e[31m' off=$'\e[0m'
[[ -t 1 ]] || bold= green= yellow= red= off=
say()  { printf '%s::%s %s\n' "$bold$green" "$off$bold" "$*$off"; }
note() { printf '   %s\n' "$*"; }
warn() { printf '%s!!%s %s\n' "$bold$yellow" "$off" "$*" >&2; }
die()  { printf '%s!!%s %s\n' "$bold$red" "$off" "$*" >&2; exit 1; }

# ---- Checks -------------------------------------------------------------------
(( EUID == 0 )) || die "Run it as root: su -, then bash setup.sh"
. /etc/os-release
[[ ${ID-} == debian && ${VERSION_CODENAME-} == trixie ]] \
    || die "This is for Debian 13 (trixie); this system is ${PRETTY_NAME:-unknown}."
[[ $(dpkg --print-architecture) == amd64 ]] || die "This is for 64-bit PCs (amd64)."

USER_=${1:-$(awk -F: '$3 >= 1000 && $3 < 60000 && $7 !~ /(nologin|false)$/ {print $1; exit}' /etc/passwd)}
[[ -n $USER_ ]] && id "$USER_" >/dev/null 2>&1 || die "No user to set up: give one, as in bash setup.sh NAME"
HOME_=$(getent passwd "$USER_" | cut -d: -f6)
[[ -d $HOME_ ]] || die "$USER_'s home, $HOME_, is missing."
# Run as the user, from their home: the working folder stays /root otherwise,
# which they can't enter (find, in build.sh, fails on it)
# Running on the system itself, or from the installer (no systemd running yet)
RUNNING=0; [[ -d /run/systemd/system ]] && RUNNING=1
as_user() { (cd "$HOME_" && runuser -u "$USER_" -- env HOME="$HOME_" TMPDIR="$TMPDIR" "$@"); }
# Network steps, tried three times: a netbook's Wi-Fi drops out now and then
retry() {
    local n
    for n in 1 2 3; do
        "$@" && return 0
        (( n < 3 )) && { warn "That failed; trying again in 10 seconds ($n of 3)"; sleep 10; }
    done
    return 1
}
export APT_OPTS="-o Acquire::Retries=5"
say "Setting up the mini edition for $USER_"

# ---- Package sources -----------------------------------------------------------
# The Wi-Fi's firmware and the CPU's microcode are in non-free-firmware; the
# install medium is no source (it's gone once the stick is out)
say "Package sources"
if [[ -f /etc/apt/sources.list ]]; then
    sed -i -E 's/^(deb(-src)? cdrom:)/# \1/' /etc/apt/sources.list
    sed -i -E '/^deb(-src)? .*(deb|security)\.debian\.org/ { / non-free-firmware( |$)/! s/$/ non-free-firmware/ }' /etc/apt/sources.list
fi
for f in /etc/apt/sources.list.d/*.sources; do
    [[ -f $f ]] || continue
    sed -i -E '/^Components:/ { / non-free-firmware( |$)/! s/$/ non-free-firmware/ }' "$f"
done
retry apt-get update -q $APT_OPTS | sed 's/^/   /'

# ---- Packages ------------------------------------------------------------------
# Without recommends: what's needed is listed, nothing else is pulled in
LIST=$(mktemp)
trap 'rm -f "$LIST"' EXIT
HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
if [[ -f $HERE/packages ]]; then
    cp "$HERE/packages" "$LIST"
else
    command -v wget >/dev/null || apt-get install -y -q wget >/dev/null
    wget -qO "$LIST" "${REPO/github.com/raw.githubusercontent.com}/$BRANCH/editions/mini/debian/packages" \
        || die "Couldn't fetch the package list from $REPO."
fi
mapfile -t PKGS < <(sed -E 's/#.*//; s/[[:space:]]+$//; s/^[[:space:]]+//; /^$/d' "$LIST")
say "Installing ${#PKGS[@]} packages"
apt-get install -y -q --no-install-recommends $APT_OPTS "${PKGS[@]}" | grep -E '^(Need to get|After this|Setting up (sway|waybar|librewolf|fish) )' | sed 's/^/   /' || true
missing=()
for p in "${PKGS[@]}"; do
    [[ $(dpkg-query -W -f '${db:Status-Status}' "$p" 2>/dev/null) == installed ]] || missing+=("$p")
done
(( ${#missing[@]} == 0 )) || die "These didn't install: ${missing[*]}. Run apt-get install -f, then this again."

# ---- Nerd Font symbols ---------------------------------------------------------
# The bar's and the pop-ups' icons. Not packaged by Debian: the official
# release, checked against the SHA-256 GitHub records for it
FONT_DIR=/usr/local/share/fonts/nerd-fonts-symbols
if ! ls "$FONT_DIR"/SymbolsNerdFont*.ttf >/dev/null 2>&1; then
    say "Fetching the Nerd Font symbols"
    read -r url sum < <(curl -fsSL --retry 5 --retry-all-errors https://api.github.com/repos/ryanoasis/nerd-fonts/releases/latest | python3 -c '
import json, sys
for a in json.load(sys.stdin).get("assets", []):
    if a["name"] == "NerdFontsSymbolsOnly.tar.xz" and (a.get("digest") or "").startswith("sha256:"):
        print(a["browser_download_url"], a["digest"][7:]); break
') || true
    tarball=$(mktemp)
    if [[ -n ${url-} ]] && curl -fsSL --retry 5 --retry-all-errors -o "$tarball" "$url" && echo "$sum  $tarball" | sha256sum -c --quiet - 2>/dev/null; then
        install -d "$FONT_DIR"
        tar -xJf "$tarball" -C "$FONT_DIR" --wildcards 'SymbolsNerdFont*.ttf'
        chmod 644 "$FONT_DIR"/*.ttf
        fc-cache -f >/dev/null
        note "Installed in $FONT_DIR"
    else
        warn "Couldn't fetch or verify them; the bar shows boxes for icons until this runs again."
    fi
    rm -f "$tarball"
fi

# ---- The desktop's files ---------------------------------------------------------
# The same steps as mbp-update: the repo, in the clone mbp-update uses later;
# build.sh --stage lays out the files (and fetches Tether and LibreWolf);
# mbp-install-files puts them in place
CLONE=$HOME_/.cache/mbp/arch-sway
say "Fetching $REPO ($BRANCH)"
as_user mkdir -p "$HOME_/.cache/mbp"
if [[ -d $CLONE/.git ]]; then
    as_user git -C "$CLONE" remote set-url origin "$REPO"
    retry as_user git -C "$CLONE" fetch -q origin "$BRANCH" || die "Couldn't fetch $REPO; check the network and run this again."
    as_user git -C "$CLONE" checkout -q -f -B "$BRANCH" FETCH_HEAD
else
    clone() { rm -rf "$CLONE"; as_user git clone -q --branch "$BRANCH" "$REPO" "$CLONE"; }
    retry clone || die "Couldn't fetch $REPO; check the network and run this again."
fi
STAGE=$(as_user mktemp -d "$TMPDIR/mbp-setup.XXXXXX")
trap 'rm -f "$LIST"; rm -rf "$STAGE"' EXIT
say "Preparing the desktop's files"
stage() { as_user bash "$CLONE/build.sh" --stage "$STAGE" mini 2>&1 | sed 's/^/   /'; }
retry stage || die "Preparing the files failed; see above."
chmod 755 "$STAGE"
say "Installing them"
bash "$STAGE/usr/local/bin/mbp-install-files" "$STAGE" / | sed 's/^/   /'
glib-compile-schemas /usr/share/glib-2.0/schemas

# The edition's memory settings: zram as large as memory (zstd), and the kernel
# settings that go with it
install -Dm644 "$STAGE/etc/systemd/zram-generator.conf" /etc/systemd/zram-generator.conf
for f in "$STAGE"/etc/sysctl.d/99-mbp-*.conf; do
    [[ -f $f ]] && install -Dm644 "$f" "/etc/sysctl.d/${f##*/}"
done

# ---- The user ---------------------------------------------------------------------
# Administrators are the wheel group, as on Arch (Settings and the polkit rule
# for Wi-Fi look for it); Debian's own sudo group stays one too
say "Setting up $USER_"
groupadd -f wheel
usermod -a -G wheel,video "$USER_"
echo "%wheel ALL=(ALL:ALL) ALL" > /etc/sudoers.d/10-wheel
chmod 440 /etc/sudoers.d/10-wheel
cat > /etc/polkit-1/rules.d/49-mbp-admin.rules <<'EOF'
// mbp (editions/mini/debian/setup.sh): wheel administers the system, as on Arch
polkit.addAdminRule(function (action, subject) {
    return ["unix-group:wheel", "unix-group:sudo"];
});
EOF
usermod -s /usr/bin/fish "$USER_"
# The default configs, where the home doesn't have them yet
as_user cp -r --update=none /etc/skel/. "$HOME_/"

# ---- Services ---------------------------------------------------------------------
say "Services"
systemctl enable -q NetworkManager bluetooth tlp earlyoom fstrim.timer systemd-timesyncd
systemctl mask -q systemd-rfkill.service systemd-rfkill.socket      # TLP handles radios
# Remote login is off until turned on in Settings → Network, unless this very
# session came in through it
if pgrep -f 'sshd(-session)?: .*@' >/dev/null; then
    note "Remote login (SSH) stays on: you're using it. Turn it off in Settings → Network."
else
    systemctl disable -q $( ((RUNNING)) && echo --now) ssh.service ssh.socket 2>/dev/null || true
fi
# Security updates, installed by themselves each day
cat > /etc/apt/apt.conf.d/20auto-upgrades <<'EOF'
APT::Periodic::Update-Package-Lists "1";
APT::Periodic::Unattended-Upgrade "1";
EOF
if (( RUNNING )); then         # from the installer, the first start does all this
    systemctl daemon-reload
    systemctl start systemd-zram-setup@zram0.service 2>/dev/null || true
    sysctl -q --system
    systemctl restart systemd-journald     # its size limits (mbp-install-files put them in)
fi

# ---- Network -----------------------------------------------------------------------
# The installer leaves the network to ifupdown (/etc/network/interfaces), which
# NetworkManager keeps its hands off. From the next start NetworkManager has it:
# the Wi-Fi network chosen in the installer becomes one of its connections
if [[ -f /etc/network/interfaces ]] && grep -qP '^iface\s+(?!lo\s)\S' /etc/network/interfaces; then
    say "Handing the network over to NetworkManager (from the next start)"
    cp --update=none /etc/network/interfaces /etc/network/interfaces.before-mbp
    python3 - <<'PYEOF'
import os, re
# Stanzas start at the left margin with these words; anything else is an
# option of the iface stanza above it. All but the loopback's are commented out.
STANZA = {"auto", "iface", "mapping", "source", "source-directory", "rename", "no-auto-down", "no-scripts"}
path = "/etc/network/interfaces"
out, current, ssid, psk = [], None, None, None
unquote = lambda v: v[1:-1] if len(v) > 1 and v[0] == v[-1] == '"' else v
for line in open(path):
    s = line.strip()
    if not s or s.startswith("#"):
        out.append(line); continue
    key, _, rest = s.partition(" ")
    rest = rest.strip()
    if key in STANZA or key.startswith("allow-"):
        current = None
        if key == "iface":
            current = rest.split()[0]
            out.append(line if current == "lo" else "# " + line)
        elif key == "auto" or key.startswith("allow-"):
            names = rest.split()
            out.append(line if names == ["lo"] else "# " + line + (f"{key} lo\n" if "lo" in names else ""))
        else:
            out.append(line)
    elif current and current != "lo":
        if key == "wpa-ssid": ssid = unquote(rest)
        if key == "wpa-psk": psk = unquote(rest)
        out.append("# " + line)
    else:
        out.append(line)
open(path, "w").write("# Networks are NetworkManager's now (mbp setup.sh); the installer's\n"
                      "# version is interfaces.before-mbp\n" + "".join(out))
if ssid:
    name = re.sub(r"[^A-Za-z0-9._-]", "_", ssid)
    conn = f"/etc/NetworkManager/system-connections/{name}.nmconnection"
    if not os.path.exists(conn):
        sec = f"\n[wifi-security]\nkey-mgmt=wpa-psk\npsk={psk}\n" if psk else ""
        fd = os.open(conn, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
        os.write(fd, (f"[connection]\nid={ssid}\ntype=wifi\n\n[wifi]\nmode=infrastructure\nssid={ssid}\n"
                      f"{sec}\n[ipv4]\nmethod=auto\n\n[ipv6]\nmethod=auto\n").encode())
        os.close(fd)
        print(f"   Wi-Fi network {ssid!r} carried over")
PYEOF
fi

# ---- Done ------------------------------------------------------------------------------
echo
say "Done."
note "Restart (systemctl reboot) and log in as $USER_ on the console: sway starts by itself."
note "Keep it current with mbp-update (security updates also install by themselves)."
