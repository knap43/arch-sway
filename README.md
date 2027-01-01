# mbp — Arch Linux ISOs with Mango, and sway for netbooks

Live USBs that boot straight into a configured tiling session, plus a one-shot installer
that puts the same system on the internal disk. Made for the 2011 MacBook Pro 13″
(A1278 / MacBookPro8,1) and the ThinkPad T460s, and fine on most Intel laptops.

There are two builds. They have the same keys, look and Settings; the mini is trimmed for small machines.

| Build | Compositor | For | New workspaces open | Bar |
|---|---|---|---|---|
| `mango` (default) | Mango (mangowm) 0.19 | the laptops above, most Intel laptops | scrolling | Waybar |
| `mini` | sway | 1 GB netbooks (below) | tabbed | Waybar |

### The mini edition

`./build.sh mini` makes a sway desktop for netbooks with 1 GB of memory and old graphics, such as the
**Dell Inspiron Mini 1018** (Atom N455, GMA 3150). Keys, look and Settings are the same as the full
build's; it differs in:

- **Drawing.** Plain sway, whose OpenGL ES 2 renderer the GMA 3150 can run (Mango's effect
  shaders don't link on it). If sway can't start with GL, it starts again in
  software (pixman) and keeps doing so; remove `~/.cache/mbp/pixman` to try GL again.
  GTK 4 apps draw with cairo.
- **Memory.** zram as large as memory (zstd), the matching kernel settings
  (`/etc/sysctl.d/99-mbp-mini.conf`), and earlyoom, which closes the biggest app before memory
  runs out instead of letting the machine stall. The system log keeps to 16 MB in memory and
  50 MB on disk (`/etc/systemd/journald.conf.d/50-mbp-mini.conf`).
- **Browser.** LibreWolf from its release tarball in `/opt/librewolf` instead of Arch's package,
  tuned in `librewolf.cfg` for 1 GB (fewer content processes, software WebRender, no hardware
  video decoding; all changeable in `about:config`). `mbp-update --force` fetches its newest release.
- **Left out.** The gaming stack (Wine, umu, MangoHud, gamemode, the emulators, RetroHub,
  tiny-games, the 32-bit libraries), toofan, Vulkan and video-decoding drivers, AMD microcode
  and the Broadcom DKMS driver (the Mini's Wi-Fi works with the kernel's own drivers).
  Tether stays.

It boots in BIOS mode, which the installer handles (GRUB). The edition is defined in
`editions/mini`: `edition.conf`, `packages` (`-name` drops a shared package) and `overlay/`.

## Build (on your Arch machine)

```sh
sudo pacman -S --needed archiso
./build.sh              # mango, the full build
./build.sh mini         # sway for 1 GB netbooks (Dell Inspiron Mini 1018)
```

The ISO lands in `out/` as `mbp-mango-<date>-x86_64.iso` or `mbp-mini-<date>-x86_64.iso`. The build needs ~15 GB free and
internet access. The live system is text only (the walkthrough and the installer, on the
console); besides it, the ISO carries a small package repository with everything the installed
system needs (~1.5 GB), so installing works offline. Those packages land
in your normal pacman cache, which the ISO build uses anyway, so nothing is downloaded twice.
It is layered on Arch's official `releng` profile, so it stays current with archiso.

## Write to USB

```sh
lsblk                                   # find the stick, e.g. /dev/sdb
sudo dd bs=4M if=out/mbp-mango-*.iso of=/dev/sdX status=progress oflag=sync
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

## Apple Silicon (M1, M2)

The ISO and `mbp-install` are for x86 only. On an Apple Silicon Mac the desktop goes on top of
[Asahi ALARM](https://asahi-alarm.org) (Arch Linux ARM with Asahi's kernel), beside macOS.
**Never erase the whole disk there**: it also holds the Mac's boot and recovery partitions.

1. **In macOS**, back up, keep the charger in, and have some 40 GB free or more. In Terminal:

   ```sh
   curl https://asahi-alarm.org/installer-bootstrap.sh | sh
   ```

   Resize macOS when it offers to, pick **Asahi Alarm Minimal**, and follow its last instructions
   to the letter: shut down fully, then hold the power button until the startup options appear.
   macOS 27 changed how the startup disk is recognised. If Linux is missing from the startup options
   after upgrading macOS, run the installer again and look for its macOS 27 boot picker fix.
2. **In the new system**, log in as `root`, password `root`. Join the Wi-Fi and make your user
   (`you` stands for its name):

   ```sh
   nmcli device wifi connect "NETWORK" password "PASSWORD"
   passwd                                  # a root password of your own
   pacman -Syu --needed sudo git
   useradd -m -G wheel you && passwd you
   echo '%wheel ALL=(ALL:ALL) ALL' > /etc/sudoers.d/10-wheel && chmod 440 /etc/sudoers.d/10-wheel
   timedatectl set-timezone Europe/Moscow
   hostnamectl set-hostname macbook
   reboot                                  # into the upgraded kernel
   ```
3. **Log in as that user** and install the desktop:

   ```sh
   git clone https://github.com/knap43/arch-sway && cd arch-sway && ./install-arm.sh
   ```

   It needs the internet throughout, and builds the four patched packages on the Mac. Reboot, log in on
   the console, and the desktop starts. Then lock root: `sudo passwd -l root`.

`install-arm.sh` leaves the disks, the kernel and the boot loader alone; `mbp-update` works as elsewhere.
What differs from x86 (`arch/aarch64/packages`): the kernel, firmware and speakers' setup are Asahi's;
RetroHub, Wine, umu, the emulators and the 32-bit libraries are left out, while tiny-games and toofan
stay; the battery's charge limit is 80% or none; Fn and the left Control key trade places
(`/etc/udev/rules.d/60-mbp-apple-fn.rules`); night light tints the display through Mango, as
wlsunset can't there. There is no ARM build of the mini edition.

## Update an installed system

No new ISO needed: run **`mbp-update`** (or Settings → About → *Update the desktop*). It fetches
this repo from GitHub, shows the commits since your install or last update, and after you agree:

- installs packages the lists have gained, together with a full `pacman -Syu`. Packages the lists
  have **dropped** are only listed, with the `sudo pacman -Rns …` command to remove them;
- replaces the scripts, Settings, launcher entries, wallpapers and the bundled apps (Tether,
  RetroHub, toofan, the emulators, the games, the browser's extensions), and removes files since dropped;
- builds and installs the patched packages (`pkgbuilds/`: kew, slurp, Thunar, Yazi, and Mango in the Mango build) when
  the repo has a new version of one;
- updates Flatpak apps (`flatpak update`);
- updates **your configs** in `~/.config`: files you never changed are replaced, new ones added;
  a file **you have changed is kept**, with the new default saved beside it as `FILE.new` (the
  summary lists them). Your Settings and shortcuts are never touched, and are applied afterwards.

`mbp-update --check` only shows what's new. It updates the build you installed (mango or mini;
a system installed as sway's full build or as Hyprland, both since dropped, has to be reinstalled);
`MBP_REPO=` and `MBP_BRANCH=` point it at another fork or branch.

**Installed before `mbp-update` existed?** Run it once from a fresh copy of the repo; from then on
it's installed:

```fish
git clone https://github.com/knap43/arch-sway /tmp/arch-sway; and /tmp/arch-sway/overlay/usr/local/bin/mbp-update
```

## What's in it

| Area | Choice |
|---|---|
| Graphics | Intel HD 3000 (MacBook, Mesa crocus) and HD 520 (ThinkPad, Mesa iris), early KMS, VA-API video decoding, Xwayland |
| Wi-Fi | NetworkManager, managed in Settings; its icon in the bar shows the signal (click for Settings, hover for the network). MacBook: `broadcom-wl-dkms` (BCM4331, built for the kernel at install); ThinkPad: iwlwifi from `linux-firmware`. `wheel` users manage networks without a password prompt, and Wi-Fi passwords are stored system-wide |
| Session | Mango (the mini: sway); swayidle/gtklock (the time at the top, the password box at the bottom, over the blurred wallpaper, or the dimmed one: Settings → Wallpaper), mako, fuzzel, foot, a volume/brightness popup with the level in per cent (on machines with 4 GB or less, wob's plain bar) |
| Shell | fish (starts the compositor on tty1) |
| Audio | PipeWire + WirePlumber, pavucontrol |
| Memory | kept low for older machines: effects (blur, shadows, animations, rounded corners, see-through) are off until turned on; the popup draws in software (~35 MB instead of ~200); Xwayland starts only when an X11 program opens; one process feeds every display's bar; Bluetooth's applet starts only when needed. The mini's sway is lighter still |
| VPN | `VPN: on` / `VPN: off` in the bar, checked every 3 s: on while Happ's core is running (Happ in `/opt/happ`) or a VPN interface is up (tun, tap, WireGuard, PPP: OpenVPN, NetworkManager's VPNs); the tooltip says which |
| Power | TLP, zram swap (zstd); lock at 5 min idle, screen off at 10, suspend at 15 on battery; battery warnings at 15% and 5% |
| Devices | USB drives and SD cards auto-mount (udiskie) into `~/External/<label>` (a link to `/run/media/$USER`, made at login and checked whenever drives change, by `mbp-drives link`; an empty `~/External` folder is replaced, one with anything in it is left alone) and show as an icon in the bar while plugged in: click opens one in Thunar, right-click (or ⌘ Delete) ejects it (unmounts and powers it off; with several drives a menu asks which), Bluetooth in Settings with an icon in the bar (on, off, connected; blueman handles pairing prompts and file transfers, started when Settings' Bluetooth page or the Bluetooth manager opens), touchpad tap-to-click, TrackPoint |
| Apps | btop, pfetch, nnn (terminal file manager), Yazi (terminal file manager with previews, in the desktop's colours, its default config in `~/.config/yazi` to edit; square corners on its pop-ups: a patched build, `pkgbuilds/yazi-mbp`), Flatpak (Flathub added; apps show up in the launcher), LibreWolf (Arch's package, set up with uBlock Origin, Vimium, Dark Reader, Sidebery (the tabs, on the right, in place of the tab bar), JustTube, SponsorBlock and the Gruvbox theme, which pacman's hook `mbp-librewolf` keeps in its policies; `LIBREWOLF_ADDONS=` at build time changes the list; square corners from `chrome/userChrome.css` and `userContent.css` in its profile, `~/.config/librewolf/librewolf/mbp.default`; on Apple Silicon Zen Browser, from Flathub, as Arch Linux ARM has no LibreWolf), mpv (hardware decoding on; F7–F9 control it via mpv-mpris), kew (terminal music player; F7–F9 control it; Shift+Z, X, C, V show the playlist, library, track and search, from the search too: a patched build, `pkgbuilds/kew-mbp`), Thunar (vim-style keys in the file list: j and k move, l opens, h goes to the parent folder; Backspace moves to the trash, as Delete does; Ctrl+J and Ctrl+K move without changing the selection and Ctrl+Space adds the file to it or takes it out, to pick several; Space previews the selected file, pictures, PDFs, text, music and video, in a floating window in the desktop's colours, where j and k go to the next and previous file, and closes it again: sushi, through `mbp-preview`; a folder opens with its top item selected; it's also the "Open file" and "Save as" window of programs that ask the desktop for one (LibreWolf, Flatpak and Qt programs), through `mbp-portal`: a patched build, `pkgbuilds/thunar-mbp`), Ristretto, Zathura, vim, the default text editor (text files open in it, in a terminal), Mousepad (Alt+J, K and L move as the arrows), Xarchiver |
| Dev | git, base-devel, vim, Python + PyGObject, GTK 4, libadwaita |
| Boot | systemd-boot on UEFI (GRUB if booted in legacy/BIOS mode) |

**Layouts.** Each workspace is *tiled*, *tabbed* or *floating*, and the bar shows which right of
the workspaces: **TILE**, **TABS** or **FLOAT**; click it for the next one. Right of it are the
workspace's windows (a tabbed one's tabs), the focused one highlighted; click one to focus it. While
windows are stashed in the scratchpad, an icon left of the layout says how many (hover for which, click
to show them), highlighted while one is on screen. Neither
compositor has a floating layout as such, so `mbp-layout` makes one: in floating mode every window
on the workspace floats, and windows opened on it or moved to it float too. A window that opens there
goes where it covers the others least, a gap from them, rather than in the middle (Settings → Windows →
*New windows find free space*, on by default; dialogs still open over their window). In both builds
one **gap** setting (Settings → Appearance → Gaps, 10 px by default, 5 px at least) sets the space between
windows, at the screen's edges and around the bar, in every layout; every window keeps its border. In Mango
the border can be double (Settings → Appearance → *Double border*): a second ring in the background colour
around it or between it and the window, as wide as *Second ring width* (a patched build, `pkgbuilds/mangowm-mbp`). The bar is
three islands (left, the clock, right). New workspaces open scrolling (the mini: tabbed), tiled or floating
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
| ⌘ E / ⌘ B | Thunar / LibreWolf |
| ⌘ V | clipboard history |
| ⌘ W, or ⌘ and a click of the mouse wheel | close window (the wheel: the one under the pointer) |
| ⌘ Tab | next window on this workspace (the next tab when tabbed) |
| ⌘ Z / ⌘ X or ⌘ ; / ⌘ ' | previous / next window or tab; add ⇧ to move the window left / right |
| ⌘ F / ⌘ ⇧ F | fullscreen / floating |
| ⌘ ⇧ C | layout menu for this workspace: tiled, tabbed or floating (Mango also scrolling: windows in a row that slides along; ⌘ H / L set a window's width; and, once turned on in Settings → Windows → In the menu, its grid, deck, centered, right tiled, dwindle and fair; `mbp-layout next` turns tiled, scrolling, grid, deck and fair the other way round) (every window floats, and so do new ones, until another layout is picked). J / K or the arrows, then Enter |
| ⌘ O / ⌘ ⇧ O | focus the other display / move the window there (with three or more: the next, left to right) |
| ⌘ C | the next layout: tiled → (scrolling →) tabbed → (Mango's others, if turned on →) floating; on an empty workspace too (in sway, only floating on or off there). Settings → Windows → In the menu picks which layouts ⌘ C and ⌘ ⇧ C offer: at first scrolling and floating (in the mini, tiled and floating) |
| ⌘ Return | tiled: this window takes the left half, the others share the right (Mango: swaps it into the master area) |
| ⌘ ⇧ Tab | cycle through all windows (the mini) |
| ⌘ Space | Mango: overview of the workspaces in use (click one, or Esc or ⌘ Space to leave). |
| ⌘ ⇧ Q | Mango: the older overview of one workspace's windows (Esc, Return or ⌘ ⇧ Q to leave); the bar says "overview" meanwhile |
| ⌘ M / ⌘ ⇧ M | show the scratchpad / stash the window there (a window shown from it: back out, tiled or floating as before); windows keep their size |
| ⌘ R | resize mode (arrows or HJKL, Esc to leave) |
| ⌘ / | keyboard shortcuts cheat sheet, in a terminal: type to search (⌘ / or Esc closes it) |
| ⌘ Ctrl S / ⌘ Ctrl ⇧ S | screenshot region (Enter takes the whole screen, Esc cancels) / whole screen (saved + copied) |
| ⌘ Esc | power menu (lock, suspend, log out, reboot, power off; J / K or the arrows, then Enter) |
| ⌘ Ctrl Esc | quit a stuck program: a small window with your programs, the busiest first; type to search, Enter quits the chosen one, Enter again (or Delete at once) forces it; Esc or ⌘ Ctrl Esc closes it |
| ⌘ Backspace / Delete | eject an external drive (a menu asks which if there are several) |
| ⌘ T | switch theme: Gruvbox (the default), Everforest, Classic or one made from a picture (terminal colours, accent colour and wallpaper together; j and k move in the menu); its last entry makes a theme from the wallpaper |
| ⌘ N | night light on / off (on by default, 4000 K) |
| ⌘ P / ⌘ [ / ⌘ ] | play-pause / previous / next, for any player |
| ⌘ = / ⌘ - / ⌘ 0 | volume up / down / mute (with the popup bar) |
| ⌘ ⇧ R | reload the config |

### Fixed

These are the same in both builds:

| Keys | Action |
|---|---|
| ⌘ arrows | focus; add ⇧ to move the window (⌘ ⇧ J K too; ⌘ ⇧ H J K L move a floating window 25 px; two at once, diagonally) |
| ⌘ H J K L | resize: narrower, taller, shorter, wider (hold to repeat) |
| ⌘ ⇧ A / ⌘ ⇧ S | take the window to the previous / next workspace |
| Win ⇧ (Mac: Option ⇧) | switch US ⇄ RU (the key just left of ⌘, plus Shift) |
| F1/F2, F5/F6, F10–F12 | screen brightness, keyboard backlight, volume (with a popup bar; the volume step is in Settings → Sound) |
| F7 / F8 / F9 | previous / play-pause / next, for any player |

### Mango

| Keys | Action |
|---|---|
| ⌘ A / ⌘ S | tag (workspace) to the left / right |
| ⌘ 1…9 / ⌘ ⇧ 1…9 | go to / send window to tag (Mango has nine) |

### sway (the mini)

| Keys | Action |
|---|---|
| ⌘ A / ⌘ S | previous / next workspace (past the last: a fresh empty one) |
| ⌘ 1…9 / ⌘ ⇧ 1…0 | go to / send window to workspace (⌘ 0 mutes, so workspace 10 is reached with ⌘ A / ⌘ S) |
| ⌘ ⇧ Space | switch focus between floating and tiled |
| ⌘ \\ | split side by side |

Focus follows the mouse pointer, displays 1080p or taller are scaled 1.5× and brightness is set to
100% at every login; all of that can be changed in *Settings* (below). Screenshots go to `~/Pictures/Screenshots`,
and to the clipboard: they paste as a path in text, as a file in file managers, as an image in editors.
Helper scripts live in `/usr/local/bin/mbp-*`. The default wallpaper is
`/usr/share/backgrounds/mbp/gruvbox-lain.jpg` (the Gruvbox theme's).

**The app launcher** (`mbp-launcher`) rises from the bottom of the screen, as macOS's dock, when the
pointer rests on the bottom edge of any screen, wherever along it that is: a list of apps' names, large enough for the mouse
(as wide as the longest);
a click starts one, and it goes away when the pointer leaves it. *Add new entry*, at the foot of the
list, adds an installed app (search, then click) or any command under a name of your own; a right click
on an entry offers to remove it. It starts empty; the entries live in `~/.config/mbp/launcher.json`.
It stays under fullscreen windows.

**Themes** (⌘ T, or *Settings* → Appearance → Theme) set the colours of the terminal, the menus (fuzzel)
and the bar, the accent colour and the wallpaper together: *Gruvbox*, the default, uses the
[Gruvbox](https://github.com/morhetz/gruvbox) dark palette, a warm sand (`cdbf9c`) as the accent and a
sepia, dithered Lain (`gruvbox-lain.jpg`; the hazy mountain lake, `gruvbox.jpg`, stays in Settings → Wallpaper);
*Classic* is grey with a blue accent and `wallpaper.jpg`; *Everforest* uses the
[Everforest](https://github.com/sainnhe/everforest) dark palette in the terminal, its text colour as the
accent and a foggy forest (`/usr/share/backgrounds/mbp/everforest.jpg`). Menus and the bar change at once;
terminals opened afterwards get the new colours; the accent and wallpaper can still be changed on their own. `mbp-conf theme NAME`
does it from a shell. Each theme has a light version, used when Settings → Appearance is Light. Themes live in `THEMES` in `mbp-conf`. The fish prompt is `[$PWD]$`, set in
`~/.config/fish/functions/fish_prompt.fish`.

**Themes from a picture.** *Settings* → Appearance → Theme's picture button (or ⌘ T → *New from the wallpaper*, or
`mbp-conf theme-from PICTURE [NAME]`) makes a theme from any picture and switches to it: the background and text are
greys tinted with the picture's most common hue, the accent is its most striking colour, and the terminal's colours lean
towards the picture's hues near each of theirs; each colour keeps a fixed lightness (in OKLCH), so text reads whatever the
picture. It has a light version too, and the picture, copied, becomes its wallpaper. They are saved in
`~/.config/mbp/themes` (a JSON file and the picture each); making one again from the same name replaces it, and *Your themes*,
below Theme in Settings, lists them with a bin button each that deletes one (as does `mbp-conf theme-remove NAME`).

Configs live in `~/.config/`: `mango/config.conf` (the mini: `sway`) and `waybar`; plus `foot`, `fuzzel`, `mako` and `fish` in both.
Autostart, idle and night light are shared by both, in `/usr/local/bin/mbp-session-start`.

## Settings

**Settings** in the launcher (or `mbp-settings [panel]`, e.g. `mbp-settings network`) is a GTK 4 app in the
desktop's square, dark style. It works the same in both builds and changes take effect at once:

| Panel | What's in it |
|---|---|
| Network | Wi-Fi on/off, networks (connect with a password, disconnect, forget), wired status, VPNs on/off |
| Bluetooth | on/off, search, pair, connect, disconnect, remove; battery level of connected devices |
| Sound | output and input device, volume, mute, how much each press of the volume keys changes it |
| Displays | per display: on/off, resolution, refresh rate, scale, rotation, position next to the built-in one (with *Keep these settings?* and a 15-second undo); brightness now and at login; night light and its temperature; scale for other displays |
| Keyboard | layouts, Alt ⇄ Win swap, Caps Lock ⇄ Escape, key repeat; every shortcut for this flavour |
| Keyboard shortcuts | change the keys of the main actions (apps, closing, fullscreen, floating, layouts, scratchpad, screenshots, power menu, eject, lock, cheat sheet...): press the new keys, add a second one or turn one off; it warns when a key is taken and can take it over. Add your own shortcuts that run any command. Moving, resizing and workspace keys stay fixed |
| Mouse & touchpad | pointer speed, left-handed, focus follows mouse, hiding the pointer when idle (3 s) and while typing, tap to click, natural scrolling, ignore while typing, three-finger swipe between workspaces |
| Appearance | theme, light or dark (Light switches to the theme's light version too: Gruvbox light, Everforest light, a light Classic; terminal, bar, menus, notifications, Thunar, the popup), text size, font (any installed family, Go Mono by default: applications, the bar, menus, notifications, the lock screen and the app launcher), a terminal font of its own (any installed monospaced family, Go Mono by default; JetBrains Mono is installed too), accent and border colour (a swatch or any colour), the pointer (a crosshair in the accent colour, the default, or the arrow), background and text colour of the terminal, bar and menus (the theme's, or any colour; a theme puts its own back), borders, gaps (one setting for every layout: between windows, at the screen's edges and around the bar's islands; 10 px by default); in Mango (not the mini) also rounded corners, animations (how windows open and close is set per layout in Settings → Windows), shadows (the bar's islands too), blur (not behind the bar while its islands have a shadow: it would smear it); flat folder and file icons (on by default: plain silhouettes in the theme's colours, the file type cut out as a label: PDF, MP3, ZIP); terminal (foot), menu (fuzzel), bar and Thunar opacity (Thunar also takes the colours) |
| Wallpaper | thumbnails from the folders you pick (several at once), or any image, chosen or dropped on the page (pictures added so are remembered, until the × in their corner; dropped folders join the folders); on the lock screen blurred or dimmed |
| Windows | whether new workspaces open tabbed, tiled, scrolling (Mango) or floating; the layouts ⌘ C and ⌘ ⇧ C offer; where new floating windows go; programs whose floating windows open at a fixed size (the others open at the size their last one had, kept with every resize); in Mango, how windows open and close in each layout (fade, zoom, slide, collapse — the top and bottom borders part from a line across the middle, and meet there, the line then drawing in from its sides — or none: slide at first, fade in floating; with Appearance → Animations on) |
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
`~/.config/mbp/generated/{sway.conf,sway-vars.conf,sway-binds.conf,mango.conf,mango-binds.conf,waybar.css,mako.conf}`, which the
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

[RetroHub](https://github.com/knap43/retrohub) is a game launcher (GTK 4, in the desktop's look), fetched when the ISO is built.
It scans `~/Games` (`Windows/` and `Linux/` inside it), runs Windows games through Proton via
umu-launcher, falls back to Wine, and starts native Linux ports directly. It also plays the consoles
below: put ROMs in `~/Games/PS1`, `PS2` or `N64` (sub-folders are categories), and RetroHub starts
them fullscreen in DuckStation, PCSX2 or Mupen64Plus. Open it from the launcher
or run `retrohub` (fish completions included); `retrohub doctor` shows the paths and runners.

- **Proton needs Vulkan**, so it works on the ThinkPad (HD 520) but not on the MacBook (HD 3000 has
  no Vulkan driver). There, set a game's runner to *Wine* in its **Edit** dialog, or rely on native ports.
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

**Write** (`mbp-write [FILE]`, in the launcher, where it opens in a terminal) is a quiet page for prose rather than
code, in the terminal, with vim-style keys: the text sits in a column in the middle, and nothing else on screen but a
dim line at the bottom with the mode (NORMAL, INSERT, VISUAL) or the `:` or `/` command being typed. Its colours are
the terminal's, so it follows the desktop's theme. It saves by itself a moment after you stop typing and when it
closes; a new piece lands in `~/Documents/Writing`, named after when it was begun. It can be the default for text
files: Settings → Default apps → Text.

**Ctrl+N** new piece, **Ctrl+O** open, **Ctrl+S** save now, **Alt+S** save as, **Ctrl+Q** or **Ctrl+W** leave,
**Alt++ / − / 0** column width, **Ctrl+T** typewriter scrolling (the line you write on stays mid-screen; on by default).
It starts in normal mode: `i a I A o O s S` to write, Esc to stop; `h j k l w b e 0 ^ $ gg G { }` with counts,
`d c y` with a motion, `dd cc yy D C Y x X p P r J u` and Ctrl+R, `v` and `V`, `/` search with `n N`, and
`:w :q :wq :x :q! :N`. `j k 0 $` work on the lines on screen, since a paragraph is one long line in prose. In insert
mode Ctrl+Z / Ctrl+Y undo and redo, Shift+arrows select, and Ctrl+C / X / V copy, cut and paste.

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
build.sh                 builds the ISO: ./build.sh [mango|mini]
install-arm.sh           installs the desktop on an Apple Silicon Mac running Arch Linux ARM
arch/aarch64/packages    what ARM adds to the package lists, and drops (-name)
packages.system          packages shared by both builds (live ISO and installed system)
pkgbuilds/               Arch packages with a patch of ours, built with the ISO and by mbp-update
  make.sh                builds them: make.sh [--outdated] [--for LIST] FOLDER
  kew-mbp/               kew: Shift+Z, X, C, V switch views from the search too
  mangowm-mbp/           Mango: double borders (border_ring_px, _color, _inside); tells mbp-layout of resizes;
                         animated resizing of tiled windows, animations per layout, one where the borders
                         part from the middle and meet there; new windows next to the focused one;
                         ⌘ ⇧ H J K L move a floating window; ⌘ ⇧ M stashes a window or brings it back;
                         floating windows stay put across suspend and open at their remembered size
  slurp-mbp/             slurp (picks a screenshot's area): Enter selects the whole screen
  thunar-mbp/            Thunar: a folder opens with its top item selected; j / k in the preview move its selection;
                         the desktop's file chooser (THUNAR_PICKER)
  yazi-mbp/              Yazi: square corners on every pop-up and plugin border
overlay/                 files copied onto both builds' root filesystems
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
  usr/local/bin/mbp-unarchive       opening an archive unpacks it next to itself, as on macOS (Xarchiver: in Open With)
  usr/local/bin/mbp-preview         Thunar's file preview (Space), in sushi
  usr/local/bin/mbp-portal          programs' file choosers: a Thunar for each (xdg-desktop-portal's backend)
  usr/lib/mbp-preview/              the preview's window: sushi without a title bar, in the desktop's colours, with j / k
  usr/local/bin/tether*             Tether launcher and the Thunar send action
compositors/<flavour>/   mango (the full build), sway (the mini's base)
  packages               the compositor and its bar
  overlay/               its config, fish autostart and (sway) workspace/window helpers
editions/mini/           sway for 1 GB netbooks: edition.conf, packages (+/- the shared ones), overlay/
```
