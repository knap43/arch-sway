# The desktop as a NixOS module: what build.sh and mbp-install set up on Arch.
#   imports = [ mbp.nixosModules.default ];  mbp.flavour = "mango";
# Users log in on the console (tty1); their shell, fish, starts the desktop.
{ self }:
{ config, lib, pkgs, ... }:
let
  cfg = config.mbp;
  desktop = pkgs.mbp-desktop.${cfg.flavour};
  sw = "/run/current-system/sw";
in
{
  options.mbp = {
    enable = lib.mkEnableOption "the mbp desktop" // { default = true; };
    flavour = lib.mkOption {
      type = lib.types.enum [ "sway" "hyprland" "mango" ];
      default = "sway";
      description = "The compositor the desktop runs on.";
    };
    flatpakApps = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Zen Browser (with uBlock Origin, Vimium and Dark Reader) and DuckStation
        from Flathub, installed at the first boot with internet (mbp-flatpak-apps).
      '';
    };
    broadcomWifi = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Broadcom's wl driver (broadcom_sta), for the Wi-Fi of older MacBooks
        (BCM4331, BCM4360 and the like). Unfree, and marked insecure in nixpkgs.
      '';
    };
  };

  config = lib.mkIf cfg.enable (lib.mkMerge [
    {
      nixpkgs.overlays = [ self.overlays.default ];
      nixpkgs.config.allowUnfree = lib.mkDefault true;
      nix.settings.experimental-features = [ "nix-command" "flakes" ];

      environment.systemPackages = with pkgs; [
        desktop
        # the session
        swaybg swayidle gtklock wlopm foot fuzzel mako grim slurp wl-clipboard cliphist libnotify
        brightnessctl playerctl wob wlsunset waybar xwayland polkit_gnome wlr-randr udiskie
        pavucontrol networkmanagerapplet pulseaudio   # pactl, for the volume keys
        glib gtk3      # gsettings, gtk-update-icon-cache (mbp-conf, mbp-icons)
        # programs
        thunar tumbler ristretto mousepad
        xarchiver zathura (mpv.override { scripts = [ mpvScripts.mpris ]; }) ffmpeg kew yt-dlp
        # the console
        btop fastfetch nnn vim git man-pages less unzip dosfstools exfatprogs squashfsTools
        ethtool pciutils usbutils python3 zenity
        # games, and the apps the Arch ISO bundles (apps.nix)
        umu-launcher wineWow64Packages.stable winetricks mangohud mupen64plus pcsx2 toofan
        mbp-apps.tether mbp-apps.retrohub mbp-apps.tiny-games mbp-apps.duckstation
        (runCommand "pcsx2-command" { } "mkdir -p $out/bin; ln -s ${pcsx2}/bin/pcsx2-qt $out/bin/pcsx2")   # RetroHub's name for it
        # icons, for what our own theme (mbp-icons) doesn't draw; the cursor
        adwaita-icon-theme hicolor-icon-theme
        (writeTextDir "share/icons/default/index.theme" "[Icon Theme]\nInherits=Adwaita\n")
      ];
      fonts.packages = with pkgs; [ noto-fonts noto-fonts-color-emoji jetbrains-mono nerd-fonts.symbols-only ];

      # Our files where the scripts look for them (desktop.nix), and the
      # launcher entries that hide or replace packages' own, first in line
      environment.pathsToLink = [ "/share/mbp" "/share/backgrounds" "/share/mime" "/share/applications"
                                  "/share/icons" "/share/glib-2.0" "/share/gtksourceview-4" ];
      environment.sessionVariables.XDG_DATA_DIRS = lib.mkBefore ([ "${sw}/share/mbp/xdg" ]
        # GSettings' schemas, for gsettings (mbp-conf sets the GTK theme and icons with it)
        ++ map (p: "${p}/share/gsettings-schemas/${p.name}")
               [ pkgs.gsettings-desktop-schemas pkgs.gtk3 pkgs.gtk4 pkgs.blueman ]);
      # The cursor: Adwaita at 24 px, as on Arch (its default-cursors package);
      # without a "default" theme the compositors draw their own, tiny one
      environment.sessionVariables.XCURSOR_THEME = "Adwaita";
      environment.sessionVariables.XCURSOR_SIZE = "24";
      environment.etc = {
        # mbp:swap_alt_win, for PC keyboards (libxkbcommon reads /etc/xkb)
        "xkb/rules/evdev".source = "${desktop}/share/mbp/xkb/rules/evdev";
        "xkb/symbols/mbp".source = "${desktop}/share/mbp/xkb/symbols/mbp";
        "xdg/user-dirs.conf".text = "enabled=False\nfilename_encoding=UTF-8\n";
      };
      systemd.packages = [ desktop ];   # tether.service (a user unit the session starts)

      # Login on the console: fish, which starts the desktop on tty1. On the
      # first login it puts the default configs in place (on Arch, /etc/skel).
      # Not on the live ISO, which is text only (iso.nix).
      programs.fish.enable = true;
      users.defaultUserShell = pkgs.fish;
      programs.fish.interactiveShellInit = "set -g fish_greeting";   # no "Welcome to fish"
      programs.fish.loginShellInit = ''
        if test (tty) = /dev/tty1; and test -z "$WAYLAND_DISPLAY"; and not test -e ~/.config/mbp; and not test -e /etc/mbp-live
            MBP_QUIET=1 mbp-home-update
            source ~/.config/fish/conf.d/10-session.fish
        end
      '';

      # Hardware and services
      hardware.graphics = {
        enable = true;
        enable32Bit = true;
        extraPackages = with pkgs; [ intel-media-driver intel-vaapi-driver ];
      };
      hardware.enableRedistributableFirmware = true;
      networking.networkmanager.enable = true;
      hardware.bluetooth.enable = true;
      services.blueman.enable = true;
      services.tlp.enable = true;
      services.power-profiles-daemon.enable = false;
      services.fstrim.enable = true;
      zramSwap = { enable = true; memoryPercent = 50; memoryMax = 4 * 1024 * 1024 * 1024; algorithm = "zstd"; };
      services.pipewire = { enable = true; pulse.enable = true; alsa.enable = true; alsa.support32Bit = true; };
      services.udisks2.enable = true;
      services.gvfs.enable = true;
      services.tumbler.enable = true;
      programs.xfconf.enable = true;    # Thunar's settings
      programs.dconf.enable = true;
      programs.dconf.profiles.user.databases = [{
        # Mousepad without its menubar, in the desktop's colours (mbp-conf
        # writes the style scheme); on Arch, a GSettings override
        settings."org/xfce/mousepad/preferences/window".menubar-visible = false;
        settings."org/xfce/mousepad/preferences/view".color-scheme = "mbp";
        # Blueman without its tray icon: the bar has its own Bluetooth icon
        # (mbp-session-start sets it too, once gsettings finds the schema)
        settings."org/blueman/general".plugin-list = [ "!StatusNotifierItem" ];
      }];
      programs.gamemode.enable = true;
      services.flatpak.enable = true;
      systemd.services.mbp-flatpak-apps = lib.mkIf cfg.flatpakApps {
        description = "Zen Browser and DuckStation from Flathub";
        wantedBy = [ "multi-user.target" ];
        wants = [ "network-online.target" ];
        after = [ "network-online.target" ];
        path = with pkgs; [ flatpak curl python3 gawk coreutils ];
        serviceConfig = {
          Type = "oneshot";
          ExecStart = "${desktop}/bin/mbp-flatpak-apps";
          Restart = "on-failure";        # offline: again in a while
          RestartSec = "10min";
        };
      };
      security.polkit.enable = true;
      security.pam.services.gtklock = { };   # the lock screen
      # Members of wheel manage network connections without a password prompt
      # (and nm-applet saves Wi-Fi passwords system-wide)
      security.polkit.extraConfig = builtins.readFile ../overlay/etc/polkit-1/rules.d/50-mbp-networkmanager.rules;
      # External storage: copies finish when the data is on the drive (see the rule)
      services.udev.extraRules = builtins.readFile ../overlay/etc/udev/rules.d/60-mbp-external-writeback.rules;
      # Bluetooth and Wi-Fi start as they were left, not blocked
      systemd.suppressedSystemUnits = [ "systemd-rfkill.service" "systemd-rfkill.socket" ];
      xdg.portal = {
        enable = true;
        extraPortals = [ pkgs.xdg-desktop-portal-gtk ];
        config.common.default = [ "gtk" ];
      };
    }

    (lib.mkIf (cfg.flavour == "sway") {
      programs.sway = { enable = true; wrapperFeatures.gtk = true; extraPackages = [ ]; };   # with its own portals
    })
    (lib.mkIf (cfg.flavour == "hyprland") {
      programs.hyprland.enable = true;
      environment.systemPackages = [ pkgs.hyprshutdown ];
    })
    (lib.mkIf (cfg.flavour == "mango") {
      programs.mango.enable = true;     # with its own portals
    })

    (lib.mkIf cfg.broadcomWifi {
      boot.kernelModules = [ "wl" ];
      boot.extraModulePackages = [ config.boot.kernelPackages.broadcom_sta ];
      boot.blacklistedKernelModules = [ "b43" "b43legacy" "bcma" "ssb" "brcmsmac" "brcmfmac" ];
      # by name: its version comes from the kernel's packages, which depend on this
      nixpkgs.config.allowInsecurePredicate = p: lib.hasPrefix "broadcom-sta" (lib.getName p);
    })
  ]);
}
