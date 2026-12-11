# The install ISO for one flavour (nix build .#iso-mango): text only. It
# logs in as "live" (no password) on tty1, where the walkthrough
# (live-welcome) ends in the installer (sudo mbp-install). The desktop is in
# the image's store, for installing without downloading it, but doesn't start.
{ self, flavour }:
{ config, lib, pkgs, modulesPath, ... }:
let
  installer = pkgs.writeScriptBin "mbp-install" (builtins.readFile ./mbp-install);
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
  mbp.broadcomWifi = true;               # older MacBooks' Wi-Fi, on the stick too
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
  # The walkthrough on tty1 after the automatic login (module.nix's desktop
  # start leaves the live system alone); `live-welcome` brings it back after Q
  programs.fish.loginShellInit = lib.mkAfter ''
    if test (tty) = /dev/tty1; and test -e /etc/mbp-live
        live-welcome
    end
  '';

  environment.etc."mbp-live".text = flavour;      # marks the live system (as on Arch)
  environment.etc."mbp/source".text = "${self}";  # the desktop's source, on the stick
  environment.etc."mbp/flake.lock" = lib.mkIf (self ? rev) { text = builtins.toJSON systemLock; };
  # nixpkgs' and the apps' sources, on the stick
  system.extraDependencies = [ pkgs.path ] ++ map (i: self.inputs.${i}.outPath) [ "tether" "retrohub" "tiny-games" ];
  environment.systemPackages = [ installer pkgs.gptfdisk pkgs.parted pkgs.curl ];
  system.stateVersion = lib.mkDefault config.system.nixos.release;
}
