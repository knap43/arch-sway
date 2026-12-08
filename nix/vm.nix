# A test machine: nix build .#nixosConfigurations.vm-mango.config.system.build.vm
# then ./result/bin/run-mbp-vm-vm. User "test", password "test", logged in on tty1.
{ lib, ... }:
{
  networking.hostName = "mbp-vm";
  users.users.test = { isNormalUser = true; password = "test"; extraGroups = [ "wheel" "video" "gamemode" ]; };
  services.getty.autologinUser = "test";
  # wlroots draws in software in QEMU's plain virtio GPU
  environment.sessionVariables = { WLR_RENDERER = "pixman"; WLR_NO_HARDWARE_CURSORS = "1"; };
  virtualisation.vmVariant.virtualisation = {
    memorySize = 4096;
    diskSize = 8192;          # MB: room for the Flathub apps
    cores = 4;
    resolution = { x = 1600; y = 900; };
    qemu.options = [ "-vga none" "-device virtio-vga" ];
  };
  boot.loader.grub.enable = false;
  fileSystems."/" = { device = "/dev/disk/by-label/nixos"; fsType = "ext4"; };
  system.stateVersion = "26.05";
}
