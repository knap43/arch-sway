{
  # The desktop for NixOS (README → NixOS): a module, and ISOs to install it.
  description = "MacBook-friendly Wayland desktop (sway, Hyprland or Mango), for NixOS";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs = { self, nixpkgs }:
    let
      system = "x86_64-linux";
      lib = nixpkgs.lib;
      flavours = [ "sway" "hyprland" "mango" ];
      pkgs = import nixpkgs { inherit system; overlays = [ self.overlays.default ]; };
      machine = flavour: extra: lib.nixosSystem {
        inherit system;
        modules = [ self.nixosModules.default { mbp.flavour = flavour; } ] ++ extra;
      };
    in
    {
      overlays.default = import ./nix/overlay.nix { inherit self; };
      nixosModules.default = import ./nix/module.nix { inherit self; };

      packages.${system} = {
        inherit (pkgs) kew;
      } // lib.listToAttrs (map (f: lib.nameValuePair "desktop-${f}" pkgs.mbp-desktop.${f}) flavours)
        # the live and install ISOs: nix build .#iso-mango
        // lib.listToAttrs (map (f: lib.nameValuePair "iso-${f}"
             (machine f [ (import ./nix/iso.nix { inherit self; flavour = f; }) ]).config.system.build.isoImage) flavours);

      nixosConfigurations = lib.listToAttrs (map (f: lib.nameValuePair "vm-${f}" (machine f [ ./nix/vm.nix ])) flavours);
    };
}
