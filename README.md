# mbp — Arch Linux ISOs with sway, Hyprland or Mango

Live USBs that boot straight into a configured tiling session, plus a one-shot installer
that puts the same system on the internal disk. Made for the 2011 MacBook Pro 13″
(A1278 / MacBookPro8,1) and the ThinkPad T460s, and fine on most Intel laptops.

There are three flavours. Each has the same apps, keys and look; only the compositor differs.
The desktop also comes for NixOS, as a module in this repo's flake (see [NixOS](#nixos)).

| Flavour | Compositor | New workspaces open | Bar |
|---|---|---|---|
| `sway` (default) | sway | tabbed | Waybar |
| `hyprland` | Hyprland 0.57 (Lua config) | tabbed | Waybar |
| `mango` | Mango (mangowm) 0.18 | scrolling | Waybar |

### The mini edition

`./build.sh mini` makes `sway` for netbooks with 1 GB of memory and old graphics, such as the
**Dell Inspiron Mini 1018** (Atom N455, GMA 3150). Keys, look and Settings are the same; it differs in:

- **Drawing.** Plain sway, whose OpenGL ES 2 renderer the GMA 3150 can run (Mango's and
  Hyprland's effect shaders don't link on it). If sway can't start with GL, it starts again in
  software (pixman) and keeps doing so; remove `~/.cache/mbp/pixman` to try GL again.
  GTK 4 apps draw with cairo.
- **Memory.** zram as large as memory (zstd), the matching kernel settings
  (`/etc/sysctl.d/99-mbp-mini.conf`), and earlyoom, which closes the biggest app before memory
  runs out instead of letting the machine stall. The system log keeps to 16 MB in memory and
  50 MB on disk (`/etc/systemd/journald.conf.d/50-mbp-mini.conf`).
- **Browser.** LibreWolf instead of Zen and Flatpak, from its release tarball in `/opt/librewolf`,
  tuned in `librewolf.cfg` for 1 GB (fewer content processes, software WebRender, no hardware
  video decoding; all changeable in `about:config`). `mbp-update --force` fetches its newest release.
- **Left out.** The gaming stack (Wine, umu, MangoHud, gamemode, the emulators, RetroHub,
  tiny-games, the 32-bit libraries), toofan, Vulkan and video-decoding drivers, AMD microcode
  and the Broadcom DKMS driver (the Mini's Wi-Fi works with the kernel's own drivers).
  Tether stays.

It boots in BIOS mode, which the installer handles (GRUB). The edition is defined in
`editions/mini`: `edition.conf`, `packages` (`-name` drops a shared package) and `overlay/`.

#### On Debian

The mini edition also comes for **Debian 13 (trixie)**, for a netbook you set up once and
leave alone: a stable base, and security updates that install by themselves.

**From its ISO.** `editions/mini/debian/build-iso.sh` makes `out/mbp-mini-debian-<version>-amd64.iso`
(no root; needs xorriso, cpio and gpg): Debian's official netinst, checked against Debian's signed
checksums, with our answers (`preseed.cfg`) and `setup.sh` on it. It boots straight into Debian's
text installer, which asks only for language, keyboard, Wi-Fi, the computer's name, your user and
password, timezone and disk: no root password (your user gets sudo), no desktop task. At the end
it runs `setup.sh` by itself (its log: `/var/log/mbp-setup.log`), which takes a while on an Atom;
installing needs the internet. Take the stick out at *Installation complete*.

**On an installed Debian.** Install it from Debian's netinst with only *standard system
utilities* (no desktop), then, on the console:

```sh
su -
wget https://raw.githubusercontent.com/knap43/arch-sway/main/editions/mini/debian/setup.sh
bash setup.sh            # or: bash setup.sh NAME, for a user other than the first
```

Either way, `setup.sh` installs the packages in `editions/mini/debian/packages` (Debian's names, no recommends),
puts the desktop's files in place the way `mbp-update` does, and sets up zram, earlyoom,
unattended-upgrades, TLP and Bluetooth. Your user joins `wheel` (the administrators, as on
Arch) and gets fish. The network moves from ifupdown to NetworkManager at the next start,
along with the Wi-Fi network you chose in the installer. Restart, log in on tty1, and sway
starts. `mbp-update` keeps it current, with apt instead of pacman.

It differs from the Arch mini in Debian's versions (sway 1.10, Waybar 0.12, libadwaita 1.7),
lxpolkit in place of polkit-gnome, Zathura's poppler backend in place of mupdf, Debian's own
kew (without our search patch), and the Nerd Font symbols, which Debian doesn't package:
`setup.sh` fetches the official release into `/usr/local/share/fonts`.

## Build (on your Arch machine)

```sh
sudo pacman -S --needed archiso
./build.sh              # sway
./build.sh hyprland
./build.sh mango
./build.sh mini         # sway for 1 GB netbooks (Dell Inspiron Mini 1018)
```

The ISO lands in `out/` as `mbp-<flavour>-<date>-x86_64.iso`. The build needs ~15 GB free and
internet access. The live system is text only (the walkthrough and the installer, on the
console); besides it, the ISO carries a small package repository with everything the installed
system needs (~1.5 GB), so installing works offline. Those packages land
in your normal pacman cache, which the ISO build uses anyway, so nothing is downloaded twice.
It is layered on Arch's official `releng` profile, so it stays current with archiso.

## Write to USB

```sh
lsblk                                   # find the stick, e.g. /dev/sdb
sudo dd bs=4M if=out/mbp-sway-*.iso of=/dev/sdX status=progress oflag=sync
```

## Boot & install

1. **MacBook:** hold **Option (⌥)** at the chime and pick **EFI Boot**.
   **ThinkPad:** press **F12** at the red logo and pick the USB stick. If it refuses to boot,
   turn off *Secure Boot* in the setup (Enter, then F1).
2. It logs in by itself (user `live`, no password) and shows the **walkthrough** on the console:
   - **Installing needs no internet.** Every package is on the stick, so the installer works offline.
   - **W** picks a Wi-Fi network (`nmtui`). Networks you join here are saved in the new system
     **with their passwords**.
   - **K** lists the installed desktop's shortcuts.
   - **Enter** starts the installer. It asks for disk, hostname, user, password, timezone and
     language, then **wipes the whole disk** (macOS or Windows included) and installs.
   - **Q** leaves for the shell; `live-welcome` brings the walkthrough back (or run
     `sudo mbp-install` yourself).
3. When it's done, press Enter to reboot. **Keep the stick in until the screen goes dark** or shows
   the maker's logo — the live system runs from it right to the end — then remove it. If the live
   system starts again, remove the stick and reboot once more.
   Log in on the console — the compositor starts by itself.

## Update an installed system

No new ISO needed: run **`mbp-update`** (or Settings → About → *Update the desktop*). It fetches
this repo from GitHub, shows the commits since your install or last update, and after you agree:

- installs packages the lists have gained, together with a full `pacman -Syu`. Packages the lists
  have **dropped** are only listed, with the `sudo pacman -Rns …` command to remove them;
- replaces the scripts, Settings, launcher entries, wallpapers and the bundled apps (Tether,
  RetroHub, toofan, the emulators, the games, Zen's extensions), and removes files since dropped;
- builds and installs the patched packages (`pkgbuilds/`, so far kew) when the repo has a new
  version of one;
- updates Zen (`flatpak update`);
- updates **your configs** in `~/.config`: files you never changed are replaced, new ones added;
  a file **you have changed is kept**, with the new default saved beside it as `FILE.new` (the
  summary lists them). Your Settings and shortcuts are never touched, and are applied afterwards.

`mbp-update --check` only shows what's new. It updates the flavour you installed;
`MBP_REPO=` and `MBP_BRANCH=` point it at another fork or branch.

**Installed before `mbp-update` existed?** Run it once from a fresh copy of the repo; from then on
it's installed:

```fish
git clone https://github.com/knap43/arch-sway /tmp/arch-sway; and /tmp/arch-sway/overlay/usr/local/bin/mbp-update
```

## NixOS

The same desktop for NixOS, as an ISO like the Arch one or as a module for a NixOS you
already have.

**The ISO.** On any machine with Nix (flakes on):

```
nix build .#iso-mango          # or .#iso-sway, .#iso-hyprland; ~3 GB, in result/iso/
```

Write it to a USB stick as above. Like the Arch ISO it is text only: it logs in as `live` (no
password) and shows the walkthrough, where Enter (or `sudo mbp-install`) installs. The desktop is
in the image, so installing doesn't download it, but it doesn't start on the stick. It asks what the
Arch installer asks and partitions the disk the same way, then writes the system's
configuration to `/etc/nixos`:
- `flake.nix`: this desktop, pinned to the ISO's revision;
- `configuration.nix`: the flavour, boot loader, hostname, timezone, language and user;
- `hardware-configuration.nix`: what NixOS found.

Broadcom Wi-Fi and Intel early KMS are switched on when the hardware has them. Then it runs
`nixos-install`. It needs the internet: what the stick doesn't hold is downloaded. Saved
Wi-Fi networks are carried over.

**The module.** `flake.nix` at the top of the repo has a NixOS module
(`nix/module.nix`) that sets up what the Arch installer does: the packages, the desktop's own
files (scripts, Settings, launcher entries, wallpapers, default configs), and the services:
NetworkManager, Bluetooth, PipeWire, TLP, zram, udisks, Flatpak, the lock screen.
Add it to your system's flake (`/etc/nixos/flake.nix`):

```nix
{
  inputs.mbp.url = "github:knap43/arch-sway";
  inputs.nixpkgs.follows = "mbp/nixpkgs";
  outputs = { nixpkgs, mbp, ... }: {
    nixosConfigurations.mymac = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [
        mbp.nixosModules.default
        ./configuration.nix
        { mbp.flavour = "mango"; }
      ];
    };
  };
}
```

Then `sudo nixos-rebuild switch --flake /etc/nixos`, and log in on the console (tty1). The
first login puts the default configs in your home folder (on Arch the installer copies them
from `/etc/skel`), and the desktop starts, as on Arch.

| Option | Default | |
|---|---|---|
| `mbp.flavour` | `"sway"` | `"sway"`, `"hyprland"` or `"mango"` |
| `mbp.broadcomWifi` | `false` | Broadcom's `wl` driver, for older MacBooks' Wi-Fi (BCM4331 and the like) |
| `mbp.flatpakApps` | `true` | Zen Browser and DuckStation from Flathub (below) |
| `mbp.enable` | `true` | |

Where things come from:
- **Mango, sway, Hyprland, PCSX2, toofan:** nixpkgs.
- **kew:** built with the same patch as on Arch (`nix/kew.nix`).
- **Tether, RetroHub and the five tiny games:** their repos, pinned in `flake.lock`
  (`nix/apps.nix`).
- **Zen Browser** (with uBlock Origin, Vimium and Dark Reader, as on Arch) **and DuckStation:**
  Flathub, where the Arch ISO gets them too. On the installed system, `mbp-flatpak-apps`
  installs them at the first boot with internet (about 2 GB), then Flatpak keeps them up to
  date. The live ISO goes without them. `duckstation` runs the Flatpak, so RetroHub finds it.

**Updates.** `mbp-update` (also Settings → About → *Update the desktop*) updates the flake's
lock file, desktop and NixOS together, rebuilds the system (`nixos-rebuild switch`), then
updates your config files the same way as on Arch: ones you haven't changed are replaced;
where you have changed one, the new version goes next to it as `FILE.new`. `mbp-update --check`
only shows what's new. The previous system stays in the boot menu.

**Try it in a VM**, from this repo (user `test`, password `test`):

```
nix build .#nixosConfigurations.vm-mango.config.system.build.vm
./result/bin/run-mbp-vm-vm
```

It draws in software, which suits sway and Mango; Hyprland needs QEMU's 3D
(`QEMU_OPTS="-device virtio-vga-gl -display gtk,gl=on"`).

The desktop and the apps move with this repo's `flake.lock`: `mbp-update` takes the newest
commit, and with it the nixpkgs and app revisions it pins.

## What's in it

| Area | Choice |
|---|---|
| Graphics | Intel HD 3000 (MacBook, Mesa crocus) and HD 520 (ThinkPad, Mesa iris), early KMS, VA-API video decoding, Xwayland |
| Wi-Fi | NetworkManager, managed in Settings; its icon in the bar shows the signal (click for Settings, hover for the network). MacBook: `broadcom-wl-dkms` (BCM4331, built for the kernel at install); ThinkPad: iwlwifi from `linux-firmware`. `wheel` users manage networks without a password prompt, and Wi-Fi passwords are stored system-wide |
| Session | sway, Hyprland or Mango; swayidle/gtklock (the time at the top, the password box at the bottom, over the blurred wallpaper, or the dimmed one: Settings → Wallpaper), mako, fuzzel, foot, a volume/brightness popup with the level in per cent (on machines with 4 GB or less, wob's plain bar) |
| Shell | fish (starts the compositor on tty1) |
| Audio | PipeWire + WirePlumber, pavucontrol |
| Memory | kept low for older machines: effects (blur, shadows, animations, rounded corners, see-through) are off until turned on; the popup draws in software (~35 MB instead of ~200); Xwayland starts only when an X11 program opens; one process feeds every display's bar; Bluetooth's applet starts only when needed. sway is the lightest flavour |
| VPN | `VPN: on` / `VPN: off` in the bar, checked every 3 s: on while Happ's core is running (Happ in `/opt/happ`) or a VPN interface is up (tun, tap, WireGuard, PPP: OpenVPN, NetworkManager's VPNs); the tooltip says which |
| Power | TLP, zram swap (zstd); lock at 5 min idle, screen off at 10, suspend at 15 on battery; battery warnings at 15% and 5% |
| Devices | USB drives and SD cards auto-mount (udiskie) and show as an icon in the bar while plugged in: click opens one in Thunar, right-click ejects it (unmounts and powers it off), Bluetooth in Settings with an icon in the bar (on, off, connected; blueman handles pairing prompts and file transfers, started when Settings' Bluetooth page or the Bluetooth manager opens), touchpad tap-to-click, TrackPoint |
| Apps | btop, fastfetch, nnn (terminal file manager), Flatpak (Flathub added; apps show up in the launcher), Zen Browser (Flatpak, preinstalled with uBlock Origin, Vimium and Dark Reader; `ZEN_EXTENSIONS=` at build time changes the list), mpv (hardware decoding on; F7–F9 control it via mpv-mpris), kew (terminal music player; F7–F9 control it; Shift+Z, X, C, V show the playlist, library, track and search, from the search too: a patched build, `pkgbuilds/kew-mbp`), Thunar (vim-style keys in the file list: j and k move, l opens, h goes to the parent folder), Ristretto, Zathura, vim, the default text editor (text files open in it, in a terminal), Mousepad (Alt+J, K and L move as the arrows), Xarchiver |
| Dev | git, base-devel, vim, Python + PyGObject, GTK 4, libadwaita |
| Boot | systemd-boot on UEFI (GRUB if booted in legacy/BIOS mode) |

**Layouts.** Each workspace is *tiled*, *tabbed* or *floating*, and the bar shows which right of
the workspaces: **TILE**, **TABS** or **FLOAT**; click it for the next one. Right of it are the
workspace's windows (a tabbed one's tabs), the focused one highlighted; click one to focus it. None of the three
compositors has a floating layout as such, so `mbp-layout` makes one: in floating mode every window
on the workspace floats, and windows opened on it or moved to it float too. In every flavour
one **gap** setting (Settings → Appearance → Gaps, 10 px by default, 5 px at least) sets the space between
windows, at the screen's edges and around the bar, in every layout; every window keeps its border. The bar is
three islands (left, the clock, right). New workspaces open tabbed (Mango: scrolling), tiled or floating
(Settings → Appearance → *New workspaces open*).

## Keys (⌘ = Mod)

⌘ is the Command key on the MacBook. On a PC keyboard such as the ThinkPad's, Alt and the Windows key
trade places, so ⌘ is the key next to the space bar there too (the Alt key), and Alt moves to the
Windows key, so the layout switch is **Win ⇧** there (Option ⇧ on the MacBook: the same spot, just left of ⌘). The choice is made per machine (anything but a Mac swaps); *Settings* →
Keyboard can turn it on or off for good. All shortcuts work in
both the US and Russian layouts. Caps Lock and Escape are swapped.

### Changeable in Settings

*Settings* → **Keyboard shortcuts** lets you change these (press the new keys; it warns about keys
already taken), remove them, give a shortcut to Settings or the lock screen, and add your own
shortcuts that run any command. The changes live in `~/.config/mbp/shortcuts.conf`; the ⌘ / cheat
sheet always shows the keys as they are now. The defaults:

| Keys | Action |
|---|---|
| ⌘ D | terminal (with Thunar focused: in the folder it shows) |
| ⌘ Space / ⌘ Q | app launcher (Mango: ⌘ Q; ⌘ Space is the overview) |
| ⌘ E / ⌘ B | Thunar / Zen Browser |
| ⌘ V | clipboard history |
| ⌘ W | close window |
| ⌘ Tab | next window on this workspace (the next tab when tabbed) |
| ⌘ Z / ⌘ X or ⌘ ; / ⌘ ' | previous / next window or tab; add ⇧ to move the window left / right |
| ⌘ F / ⌘ ⇧ F | fullscreen / floating |
| ⌘ ⇧ C | layout menu for this workspace: tiled, tabbed or floating (Mango also scrolling: windows in a row that slides along; ⌘ H / L set a window's width) (every window floats, and so do new ones, until another layout is picked). J / K or the arrows, then Enter |
| ⌘ O / ⌘ ⇧ O | focus the other display / move the window there (with three or more: the next, left to right) |
| ⌘ C | the next layout: tiled → (scrolling →) tabbed → floating. Settings → Windows → In the menu picks which layouts ⌘ C and ⌘ ⇧ C offer: at first scrolling and floating (outside Mango, tiled and floating) |
| ⌘ Return | tiled: this window takes the left half, the others share the right (Mango: swaps it into the master area) |
| ⌘ ⇧ Tab | cycle through all windows (sway, Hyprland) |
| ⌘ Space | Mango: overview of the workspaces in use (click one, or Esc or ⌘ Space to leave). The older overview of one workspace's windows has no key at first (Settings → Keyboard shortcuts) |
| ⌘ \` / ⌘ ⇧ \` | show / stash scratchpad |
| ⌘ R | resize mode (arrows or HJKL, Esc to leave) |
| ⌘ / | keyboard shortcuts cheat sheet, in a terminal: type to search (⌘ / or Esc closes it) |
| ⌘ Ctrl S / ⌘ Ctrl ⇧ S | screenshot region / whole screen (saved + copied) |
| ⌘ Esc | power menu (lock, suspend, log out, reboot, power off; J / K or the arrows, then Enter) |
| ⌘ T | switch theme: Gruvbox (the default), Everforest or Classic (terminal colours, accent colour and wallpaper together; j and k move in the menu) |
| ⌘ N | night light on / off (on by default, 4000 K) |
| ⌘ P / ⌘ [ / ⌘ ] | play-pause / previous / next, for any player |
| ⌘ = / ⌘ - / ⌘ 0 | volume up / down / mute (with the popup bar) |
| ⌘ ⇧ R | reload the config |

### Fixed

These are the same in every flavour:

| Keys | Action |
|---|---|
| ⌘ arrows | focus; add ⇧ to move the window (⌘ ⇧ J K too) |
| ⌘ H J K L | resize: narrower, taller, shorter, wider (hold to repeat) |
| ⌘ ⇧ A / ⌘ ⇧ S | take the window to the previous / next workspace |
| Win ⇧ (Mac: Option ⇧) | switch US ⇄ RU (the key just left of ⌘, plus Shift) |
| F1/F2, F5/F6, F10–F12 | screen brightness, keyboard backlight, volume (with a popup bar; the volume step is in Settings → Sound) |
| F7 / F8 / F9 | previous / play-pause / next, for any player |

### sway

| Keys | Action |
|---|---|
| ⌘ A / ⌘ S | previous / next workspace (past the last: a fresh empty one) |
| ⌘ 1…9 / ⌘ ⇧ 1…0 | go to / send window to workspace (⌘ 0 mutes, so workspace 10 is reached with ⌘ A / ⌘ S) |
| ⌘ ⇧ Space | switch focus between floating and tiled |
| ⌘ \\ | split side by side |

### Hyprland

| Keys | Action |
|---|---|
| ⌘ A / ⌘ S | previous / next workspace (past the last: a fresh empty one) |
| ⌘ 1…9 / ⌘ ⇧ 1…0 | go to / send window to workspace (⌘ 0 mutes, so workspace 10 is reached with ⌘ A / ⌘ S) |
| ⌘ ⇧ Space | switch focus between floating and tiled |
| ⌘ \\ | open the next window to the right |

### Mango

| Keys | Action |
|---|---|
| ⌘ A / ⌘ S | tag (workspace) to the left / right |
| ⌘ 1…9 / ⌘ ⇧ 1…9 | go to / send window to tag (Mango has nine) |

Focus follows the mouse pointer, displays 1080p or taller are scaled 1.5× and brightness is set to
100% at every login; all of that can be changed in *Settings* (below). Screenshots go to `~/Pictures/Screenshots`.
Helper scripts live in `/usr/local/bin/mbp-*`. The default wallpaper is
`/usr/share/backgrounds/mbp/gruvbox-lain.jpg` (the Gruvbox theme's).

**Themes** (⌘ T, or *Settings* → Appearance → Theme) set the colours of the terminal, the menus (fuzzel)
and the bar, the accent colour and the wallpaper together: *Gruvbox*, the default, uses the
[Gruvbox](https://github.com/morhetz/gruvbox) dark palette, a warm sand (`cdbf9c`) as the accent and a
sepia, dithered Lain (`gruvbox-lain.jpg`; the hazy mountain lake, `gruvbox.jpg`, stays in Settings → Wallpaper);
*Classic* is grey with a blue accent and `wallpaper.jpg`; *Everforest* uses the
[Everforest](https://github.com/sainnhe/everforest) dark palette in the terminal, its green as the
accent and a foggy forest (`/usr/share/backgrounds/mbp/everforest.jpg`). Menus and the bar change at once;
terminals opened afterwards get the new colours; the accent and wallpaper can still be changed on their own. `mbp-conf theme NAME`
does it from a shell. Each theme has a light version, used when Settings → Appearance is Light. Themes live in `THEMES` in `mbp-conf`. The fish prompt is `[$PWD]$`, set in
`~/.config/fish/functions/fish_prompt.fish`.

Configs live in `~/.config/`: `sway`, `hypr/hyprland.lua` or `mango/config.conf`, and `waybar`; plus `foot`, `fuzzel`, `mako` and `fish` in every flavour.
Autostart, idle and night light are shared by all three, in `/usr/local/bin/mbp-session-start`.

## Settings

**Settings** in the launcher (or `mbp-settings [panel]`, e.g. `mbp-settings network`) is a GTK 4 app in the
desktop's square, dark style. It works the same in all three flavours and changes take effect at once:

| Panel | What's in it |
|---|---|
| Network | Wi-Fi on/off, networks (connect with a password, disconnect, forget), wired status, VPNs on/off |
| Bluetooth | on/off, search, pair, connect, disconnect, remove; battery level of connected devices |
| Sound | output and input device, volume, mute, how much each press of the volume keys changes it |
| Displays | per display: on/off, resolution, refresh rate, scale, rotation, position next to the built-in one (with *Keep these settings?* and a 15-second undo); brightness now and at login; night light and its temperature; scale for other displays |
| Keyboard | layouts, Alt ⇄ Win swap, Caps Lock ⇄ Escape, key repeat; every shortcut for this flavour |
| Keyboard shortcuts | change the keys of the main actions (apps, closing, fullscreen, floating, layouts, scratchpad, screenshots, power menu, lock, cheat sheet...): press the new keys, add a second one or turn one off; it warns when a key is taken and can take it over. Add your own shortcuts that run any command. Moving, resizing and workspace keys stay fixed |
| Mouse & touchpad | pointer speed, left-handed, focus follows mouse, hiding the pointer when idle (3 s) and while typing, tap to click, natural scrolling, ignore while typing, three-finger swipe between workspaces |
| Appearance | theme, light or dark (Light switches to the theme's light version too: Gruvbox light, Everforest light, a light Classic; terminal, bar, menus, notifications, Thunar, the popup), text size, accent and border colour (a swatch or any colour), background and text colour of the terminal, bar and menus (the theme's, or any colour; a theme puts its own back), borders, gaps (one setting for every layout: between windows, at the screen's edges and around the bar's islands; 10 px by default); in Hyprland and Mango also rounded corners, animations, shadows (the bar's islands too), blur (in Mango not behind the bar while its islands have a shadow: it would smear it); flat folder and file icons (on by default: plain silhouettes in the theme's colours, the file type cut out as a label: PDF, MP3, ZIP); terminal (foot), menu (fuzzel), bar and Thunar opacity (Thunar also takes the colours) |
| Wallpaper | thumbnails from the folders you pick (several at once), or any image; on the lock screen blurred or dimmed |
| Windows | whether new workspaces open tabbed, tiled, scrolling (Mango) or floating; the layouts ⌘ C and ⌘ ⇧ C offer |
| Notifications | do not disturb, how long they stay, where they appear, show the last one again |
| Power | battery charge, health and power draw; lock / screen off / suspend times; what closing the lid does |
| Date & time | automatic time, time zone, setting the time by hand |
| Users | your account and password; add or remove users (administrators can use sudo) |
| Default apps | browser, email, files, text, images, video, music, PDFs, archives |
| About | computer name (editable), model, processor, memory, graphics, disk, system, kernel, uptime |

The rarer things open the full tools: *All connections* (`nm-connection-editor`) for static addresses, enterprise
Wi-Fi and new VPNs; the Bluetooth manager (`blueman-manager`); and the volume control (`pavucontrol`) for
per-app volumes. The lid and user changes ask for an administrator's password (polkit).

The desktop settings live in `~/.config/mbp/settings.conf`; `mbp-conf` turns them into
`~/.config/mbp/generated/{sway.conf,sway-vars.conf,sway-binds.conf,hyprland.lua,mango.conf,mango-binds.conf,waybar.css,mako.conf}`, which the
compositors, Waybar and mako load after their own defaults (regenerated at every login for the machine it runs on).
Edit the file by hand if you like, then run `mbp-conf apply`. In Mango, a rotated display isn't remembered
after logging out: its display rules have no rotation.

## Tether (phone and computer bridge)

[Tether](https://github.com/knap43/tether) is fetched when the ISO is built and installed in full: clipboard
sync, file sharing and folder sync, the phone's notifications on the desktop, the phone's audio and screen
here, playing what the phone shares, and commands. Remote control of this computer from the phone and the
remote shell start switched off, as Tether ships them (remote control needs GNOME, so it can't work here).

- Open **Tether** from the launcher to pair your phone or another computer.
- **Clipboard** syncs automatically (via wl-clipboard; the service starts after login).
- **Send files:** right-click in Thunar → *Send with Tether*. With several devices connected,
  a menu asks which one. Incoming files land in `~/Downloads/Tether`.
- **Browse the phone** in Thunar (WebDAV, through `gvfs-dnssd`), and set up **folder sync** in the Tether window.
- The window has the same square look and colours as Settings, following its theme and accent
  colour: mbp-conf writes `~/.config/tether/style.css` from Settings' own stylesheet whenever the
  settings change (reopen Tether's window to see a change).

To build with a different copy of Tether: `TETHER_REPO=/path/or/url ./build.sh`.

## RetroHub (game launcher)

[RetroHub](https://github.com/knap43/retrohub) is a terminal game launcher, fetched when the ISO is built.
It scans `~/Games` (`Windows/` and `Linux/` inside it), runs Windows games through Proton via
umu-launcher, falls back to Wine, and starts native Linux ports directly. It also plays the consoles
below: put ROMs in `~/Games/PS1`, `PS2` or `N64` (sub-folders are categories), and RetroHub starts
them fullscreen in DuckStation, PCSX2 or Mupen64Plus. Open it from the launcher
or run `retrohub` (fish completions included); `retrohub doctor` shows the paths and runners.

- **Proton needs Vulkan**, so it works on the ThinkPad (HD 520) but not on the MacBook (HD 3000 has
  no Vulkan driver). There, set a game's runner to *Wine* with `e`, or rely on native ports.
- umu downloads UMU-Proton (or GE-Proton) on the first Windows launch, so that needs a connection.
- `winetricks`, `gamemode` (`gamemoderun %command%`) and `mangohud` (`MANGOHUD=1 %command%`) are
  installed; users are in the `gamemode` group.
- The multilib repository is enabled on the installed system for umu-launcher and the 32-bit drivers.

To build with a different copy: `RETROHUB_REPO=/path/or/url ./build.sh`.

## Emulators

| system | emulator | how it's installed |
|---|---|---|
| PlayStation | [DuckStation](https://github.com/stenzek/duckstation) | its AppImage, unpacked into `/opt/duckstation` |
| PlayStation 2 | [PCSX2](https://github.com/PCSX2/pcsx2) | its AppImage (latest stable), unpacked into `/opt/pcsx2` |
| Nintendo 64 | mupen64plus | Arch package; the launcher entry asks for a ROM (Esc quits) |

`build.sh` downloads the two AppImages (cached in `./cache`), checks them against the SHA-256 GitHub
records for each release asset, and unpacks them, so they need no FUSE and start a little quicker. If
one can't be fetched or verified, the ISO is built without it. They update with the next ISO build.

DuckStation and PCSX2 need a BIOS dumped from your own console; point them at it on first start.
PCSX2 asks a lot of the graphics, so expect the ThinkPad to manage far more than the MacBook.

## Write (writing app)

**Write** (`mbp-write [FILE]`, in the launcher) is a quiet window for prose rather than code: the text sits in
a column in the middle of the window, aligned to its left edge, and nothing else on screen but, with vim-style keys on, a dim line at the bottom with the
mode (NORMAL, INSERT, VISUAL) or the `:` command being typed. It takes the desktop's colours, accent and see-through background (the terminal's
opacity), so blur shows behind it when it's on, and follows theme changes while open. It saves by itself a moment
after you stop typing and when it closes; a new piece lands in `~/Documents/Writing`, named after when it was begun.
It can be the default for text files: Settings → Default apps → Text.

**Ctrl+N** new window, **Ctrl+O** open, **Ctrl+S** save now, **Ctrl+Shift+S** save as, **Ctrl+W** close,
**Ctrl++ / − / 0** text size, **Ctrl+T** typewriter scrolling (the line you write on stays mid-screen; on by default),
**Ctrl+Alt+V** vim-style keys (also Settings → Keyboard). With those on: Esc for normal mode; `i a I A o O s S`,
`h j k l w b e 0 ^ $ gg G { }` with counts, `d c y` with a motion, `dd cc yy D C Y x X p P r J u` and Ctrl+R,
`v` and `V`, `/` search with `n N`, and `:w :q :wq :x :q! :N`. `j k 0 $` work on the lines on screen,
since a paragraph is one long line in prose.

## toofan (typing practice)

[toofan](https://github.com/vyrx-dev/toofan), a typing-speed test for the terminal, is in the launcher and on the
command line (`toofan`): English words or real code snippets, live WPM and accuracy, a review of your mistakes,
ranks and races against your own last ten tests. **Ctrl+T** cycles its themes, **Ctrl+P** opens your profile.
Everything stays local, in `~/.config/toofan`. The build bundles the latest release's binary, checked against the
release's checksums (`TOOFAN_VERSION=2.4.2 ./build.sh` pins one); if GitHub can't be reached, it's left out.

## Games

Five tiny dark-fantasy games from `knap43/tiny-games` are fetched at build time and appear in the launcher:
**Graven** (top-down roguelike), **Vigil** (wave survival), **Litany** (typing game; switch to the US
layout first), **Cenotaph** (turn-based tactics) and **Reliquary** (deck builder). They start fullscreen; F11 gives a window. The repository is private, so the build uses your
git login (HTTPS credentials, or `GAMES_REPO=git@github.com:knap43/tiny-games.git ./build.sh` for SSH);
without access the ISO is built without them. Best scores are kept in `~/.local/share/<game>`.

## Layout

```
build.sh                 builds the ISO: ./build.sh [sway|hyprland|mango]
packages.system          packages shared by every flavour (live ISO and installed system)
pkgbuilds/               Arch packages with a patch of ours, built with the ISO and by mbp-update
  make.sh                builds them: make.sh [--outdated] FOLDER
  kew-mbp/               kew: Shift+Z, X, C, V switch views from the search too
overlay/                 files copied onto every flavour's root filesystem
  etc/skel/.config       shared desktop configs (also copied to the installed system)
  usr/local/bin/mbp-install         the installer
  usr/local/bin/mbp-session-start   autostart, idle/lock, night light (all compositors)
  usr/local/bin/mbp-settings        starts Settings (the app lives in usr/lib/mbp-settings)
  usr/lib/mbp-settings/             the Settings app (Python, GTK 4) and its pkexec helper
  usr/local/bin/mbp-conf            the desktop settings: settings.conf -> each compositor's snippet, apply
  usr/local/bin/mbp-*               power menu, screenshot, OSD, battery, night-light and idle helpers
  etc/xkb/                          the mbp:swap_alt_win keyboard option (Alt ⇄ Win on PC keyboards)
  usr/local/bin/live-user-setup     creates the live user at boot
  usr/local/bin/live-welcome        the live ISO's walkthrough on the console, ending in the installer
  usr/local/bin/tether*             Tether launcher and the Thunar send action
compositors/<flavour>/
  packages               the compositor and its bar
  overlay/               its config, fish autostart and (sway) workspace/window helpers
editions/mini/           sway for 1 GB netbooks: edition.conf, packages (+/- the shared ones), overlay/
  debian/setup.sh        the same edition on Debian 13: makes a netinst install into it
  debian/build-iso.sh    its ISO: Debian's netinst with preseed.cfg and setup.sh, to out/
  debian/packages        its packages, in Debian's names (also read by mbp-update there)
flake.nix                NixOS: the module, packages, ISOs (iso-<flavour>), test VMs (vm-<flavour>)
nix/
  module.nix             the desktop as a NixOS module (mbp.flavour, mbp.broadcomWifi, mbp.flatpakApps)
  desktop.nix            the desktop's own files as a package, paths moved to the system profile
  apps.nix               Tether, RetroHub, the tiny games, the duckstation command
  iso.nix                the live and install ISO
  mbp-install            its installer: partitions, writes /etc/nixos, nixos-install
  mbp-flatpak-apps       Zen (with its extensions) and DuckStation from Flathub, at first boot
  kew.nix                kew with our patch
  mbp-update             updates on NixOS: flake lock, nixos-rebuild, your configs
  mbp-home-update        puts the default configs in your home (first login, and mbp-update)
  vm.nix                 the test VMs
```
