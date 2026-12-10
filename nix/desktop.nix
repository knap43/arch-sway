# The desktop's own files for one flavour: the mbp-* scripts, Settings, the
# launcher entries, wallpapers and the default home configs (share/mbp/skel).
# On Arch these live in /usr/local and /etc/skel; here every path to them is
# rewritten to the system profile (/run/current-system/sw), which stays put
# from one generation to the next (settings files keep the wallpaper's path).
{ lib, stdenvNoCC, python3, bash, wrapGAppsHook4, gobject-introspection, gtk4, libadwaita,
  gtk4-layer-shell, networkmanager, polkit_gnome, flavour, version }:
let
  sw = "/run/current-system/sw";
  src = ../.;
  py = python3.withPackages (ps: [ ps.pygobject3 ]);
  # Installing and updating an Arch system, and the Arch live session (the
  # NixOS ISO has its own installer: iso.nix)
  archOnly = [ "live-user-setup" "mbp-flatpak-live" "mbp-install" "mbp-install-files" "mbp-update"
               "tether" "retrohub" ];   # these two: their packages' own (apps.nix)
in
stdenvNoCC.mkDerivation {
  pname = "mbp-desktop-${flavour}";
  version = builtins.substring 0 7 version;
  src = lib.fileset.toSource {
    root = src;
    fileset = lib.fileset.unions [ ../overlay (src + "/compositors/${flavour}") ../README.md
                                   ./mbp-update ./mbp-home-update ./mbp-flatpak-apps ];
  };
  nativeBuildInputs = [ wrapGAppsHook4 gobject-introspection ];
  buildInputs = [ py bash gtk4 libadwaita gtk4-layer-shell networkmanager ];
  dontWrapGApps = true;   # only the two programs that use GTK, below

  installPhase = ''
    runHook preInstall
    o=overlay f=compositors/${flavour}/overlay
    mkdir -p $out/bin $out/lib $out/share/mbp/skel $out/share/mbp/xdg $out/share/applications
    cp -r $o/usr/local/bin/. $out/bin/
    if [ -d $f/usr/local/bin ]; then cp -r $f/usr/local/bin/. $out/bin/; fi
    for n in ${toString archOnly}; do rm $out/bin/$n; done
    install -m755 nix/mbp-update nix/mbp-home-update nix/mbp-flatpak-apps $out/bin/
    cp -r $o/usr/lib/mbp-settings $out/lib/
    cp -r $o/usr/local/share/mbp/. $out/share/mbp/
    cp -r $o/etc/skel/. $f/etc/skel/. $out/share/mbp/skel/
    # Entries that hide or replace packages' own: first in XDG_DATA_DIRS (module.nix)
    cp -r $o/usr/local/share/applications $out/share/mbp/xdg/
    # Write is an app of its own, not a replacement: where NixOS indexes file types (Default apps)
    mv $out/share/mbp/xdg/applications/org.mbp.Write.desktop $out/share/applications/
    cp -r $o/usr/share/backgrounds $out/share/
    cp $o/usr/share/applications/{dev.tether.Tether,retrohub}.desktop $out/share/applications/
    install -Dm644 -t $out/share/polkit-1/actions $o/usr/share/polkit-1/actions/*
    install -Dm644 -t $out/lib/systemd/user $o/etc/systemd/user/tether.service
    install -Dm644 -t $out/share/mbp/xkb/rules $o/etc/xkb/rules/evdev
    install -Dm644 -t $out/share/mbp/xkb/symbols $o/etc/xkb/symbols/mbp
    install -Dm644 README.md $out/share/mbp/README.md
    echo ${flavour} > $out/share/mbp/flavour
    echo ${version} > $out/share/mbp/version
    runHook postInstall
  '';

  postInstall = ''
    grep -rlIZ /usr/ $out | xargs -0 sed -i \
      -e 's|/usr/local/share/mbp|${sw}/share/mbp|g' \
      -e 's|/usr/lib/mbp-settings|${placeholder "out"}/lib/mbp-settings|g' \
      -e 's|/usr/share/backgrounds|${sw}/share/backgrounds|g' \
      -e 's|/usr/share/mime|${sw}/share/mime|g' \
      -e 's|/usr/share/zoneinfo|/etc/zoneinfo|g' \
      -e 's|/usr/bin/fish|${sw}/bin/fish|g' \
      -e 's|/usr/lib/polkit-gnome/|${polkit_gnome}/libexec/|g' \
      -e 's|/usr/lib/libgtk4-layer-shell.so|${gtk4-layer-shell}/lib/libgtk4-layer-shell.so|g' \
      -e 's|/usr/local/bin/|${sw}/bin/|g'
    # pkexec runs the helper with a bare PATH
    sed -i '/^set -euo pipefail/a PATH=/run/wrappers/bin:${sw}/bin:$PATH' $out/lib/mbp-settings/mbp-settings-helper
  '';

  postFixup = ''
    for p in mbp-settings mbp-osd-popup mbp-write; do
      wrapProgram $out/bin/$p "''${gappsWrapperArgs[@]}"
    done
  '';

  meta.platforms = lib.platforms.linux;
}
