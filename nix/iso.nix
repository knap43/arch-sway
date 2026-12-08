# The live and install ISO for one flavour (nix build .#iso-mango): boots
# into the desktop as "live", no password; the welcome window, or
# sudo mbp-install, puts it on the internal disk.
{ self, flavour }:
{ config, lib, pkgs, modulesPath, ... }:
let
  installer = pkgs.writeScriptBin "mbp-install" (builtins.readFile ./mbp-install);
  welcome = pkgs.runCommand "mbp-live-welcome-entry" { } ''
    install -Dm644 ${../overlay/usr/share/applications/live-welcome.desktop} $out/share/applications/live-welcome.desktop
  '';
  # The installed system's flake.lock: this desktop at the ISO's revision, and
  # the nixpkgs it was built with. Both are on the stick (below), so the
  # install doesn't download them; mbp-update moves them on later.
  lock = builtins.fromJSON (builtins.readFile ../flake.lock);
  repo = { type = "github"; owner = "knap43"; repo = "arch-sway"; };
  # every node of this repo's own lock (nixpkgs and the apps), under "mbp"
  systemLock = {
    version = 7;
    root = "root";
    nodes = builtins.removeAttrs lock.nodes [ lock.root ] // {
      root.inputs = { mbp = "mbp"; nixpkgs = [ "mbp" "nixpkgs" ]; };
      mbp = {
        inputs = lock.nodes.${lock.root}.inputs;
        locked = repo // { inherit (self) rev lastModified narHash; };
        original = repo;
      };
    };
  };
in
{
  imports = [ "${modulesPath}/installer/cd-dvd/installation-cd-base.nix" ];

  mbp.flavour = flavour;
  mbp.broadcomWifi = true;               # older MacBooks' Wi-Fi, in the live session too
  mbp.flatpakApps = false;               # Zen and DuckStation: on the installed system
  image.baseName = lib.mkForce "mbp-${flavour}-nixos-${config.system.nixos.label}";
  isoImage.appendToMenuLabel = " (mbp-${flavour})";
  networking.hostName = "mbp-live";
  # (no networking.wireless override: NetworkManager runs wpa_supplicant
  # through it, and without it finds no Wi-Fi networks)

  users.users.live = {
    isNormalUser = true;
    extraGroups = [ "wheel" "networkmanager" "video" "gamemode" ];
    initialHashedPassword = "";
  };
  services.getty.autologinUser = lib.mkForce "live";
  security.sudo.wheelNeedsPassword = false;
  # The lock screen (after 5 idle minutes) opens with an empty password, as on Arch
  security.pam.services.gtklock.allowNullPassword = true;

  environment.etc."mbp-live".text = flavour;      # marks the live session (as on Arch)
  environment.etc."mbp/source".text = "${self}";  # the desktop's source, on the stick
  environment.etc."mbp/flake.lock" = lib.mkIf (self ? rev) { text = builtins.toJSON systemLock; };
  # nixpkgs' and the apps' sources, on the stick
  system.extraDependencies = [ pkgs.path ] ++ map (i: self.inputs.${i}.outPath) [ "tether" "retrohub" "tiny-games" ];
  environment.systemPackages = [ installer welcome pkgs.gptfdisk pkgs.parted pkgs.curl ];
  system.stateVersion = lib.mkDefault config.system.nixos.release;
}
