# The packages the desktop adds to nixpkgs: itself (one per flavour) and kew
# with our patch, in place of kew.
{ self }:
final: prev: {
  kew = final.callPackage ./kew.nix { inherit (prev) kew; };
  mbp-apps = final.callPackage ./apps.nix { inherit (self) inputs; };
  mbp-desktop = final.lib.genAttrs [ "sway" "hyprland" "mango" ] (flavour:
    final.callPackage ./desktop.nix {
      inherit flavour;
      version = self.rev or self.dirtyRev or "unknown";
    });
}
