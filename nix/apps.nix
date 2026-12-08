# The apps the Arch ISO bundles, from their own repos (flake inputs, pinned in
# flake.lock): Tether, RetroHub and the tiny games; and a "duckstation"
# command for DuckStation, which comes from Flathub (mbp-flatpak-apps).
# PCSX2 and toofan come from nixpkgs (module.nix).
{ lib, stdenvNoCC, python3, makeWrapper, wrapGAppsHook4, gobject-introspection, gtk4, libadwaita,
  writeShellScriptBin, inputs }:
let
  sw = "/run/current-system/sw";
in
{
  # Clipboard and file sharing with the phone and other computers
  tether = stdenvNoCC.mkDerivation {
    pname = "tether";
    version = builtins.substring 0 7 (inputs.tether.rev or "unknown");
    src = inputs.tether;
    nativeBuildInputs = [ wrapGAppsHook4 gobject-introspection makeWrapper ];
    buildInputs = [ gtk4 libadwaita ];
    dontWrapGApps = true;
    installPhase = let py = python3.withPackages (ps: [ ps.aiohttp ps.cryptography ps.pygobject3 ]); in ''
      mkdir -p $out/lib/tether $out/bin
      cp -r linux/tether $out/lib/tether/
      install -Dm644 linux/desktop/dev.tether.Tether.svg $out/share/icons/hicolor/scalable/apps/dev.tether.Tether.svg
      # as on Arch (overlay/usr/local/bin/tether): light or dark from the desktop's settings
      cat > $out/bin/tether <<SH
      #!${stdenvNoCC.shell}
      if [ -z "\''${TETHER_COLOR_SCHEME-}" ]; then
          TETHER_COLOR_SCHEME=\$(${sw}/bin/mbp-conf get THEME 2>/dev/null)
          export TETHER_COLOR_SCHEME
      fi
      PYTHONPATH="$out/lib/tether\''${PYTHONPATH:+:\$PYTHONPATH}" exec ${py}/bin/python3 -m tether "\$@"
      SH
      chmod +x $out/bin/tether
    '';
    postFixup = ''wrapProgram $out/bin/tether "''${gappsWrapperArgs[@]}"'';
  };

  # Terminal game launcher: Proton (umu-launcher), Wine, emulators, native games
  retrohub = stdenvNoCC.mkDerivation {
    pname = "retrohub";
    version = builtins.substring 0 7 (inputs.retrohub.rev or "unknown");
    src = inputs.retrohub;
    installPhase = let py = python3.withPackages (ps: [ ps.textual ]); in ''
      mkdir -p $out/lib/retrohub $out/bin
      cp -r src/retrohub $out/lib/retrohub/
      install -Dm644 packaging/retrohub.fish $out/share/fish/vendor_completions.d/retrohub.fish
      printf '#!%s\nPYTHONPATH=%s exec %s -m retrohub "$@"\n' ${stdenvNoCC.shell} $out/lib/retrohub ${py}/bin/python3 > $out/bin/retrohub
      chmod +x $out/bin/retrohub
    '';
  };

  # The games from tiny-games the Arch ISO has (build.sh, GAMES)
  tiny-games = stdenvNoCC.mkDerivation {
    pname = "tiny-games";
    version = builtins.substring 0 7 (inputs.tiny-games.rev or "unknown");
    src = inputs.tiny-games;
    installPhase = let
      py = python3.withPackages (ps: [ ps.pygame ]);
      games = [
        [ "graven" "Tiny dark-fantasy top-down roguelike" "Game;ActionGame;" ]
        [ "vigil" "Dark-fantasy wave survival: auto-weapons, souls, a shop between waves" "Game;ActionGame;" ]
        [ "litany" "Dark-fantasy typing game: banish the shades closing in" "Game;ActionGame;" ]
        [ "cenotaph" "Dark-fantasy turn-based tactical roguelike: every move is an attack" "Game;StrategyGame;" ]
        [ "reliquary" "Dark-fantasy roguelike deck builder: three acts, cards, relics" "Game;CardGame;StrategyGame;" ]
      ];
      one = g: let name = builtins.elemAt g 0; in ''
        install -Dm644 ${name}/${name}.py $out/lib/tiny-games/${name}.py
        printf '#!%s\nexec %s %s "$@"\n' ${stdenvNoCC.shell} ${py}/bin/python3 $out/lib/tiny-games/${name}.py > $out/bin/${name}
        chmod +x $out/bin/${name}
        printf '[Desktop Entry]\nType=Application\nName=%s\nComment=%s\nExec=%s\nIcon=applications-games\nTerminal=false\nCategories=%s\n' \
          ${lib.escapeShellArgs [ (lib.toUpper (lib.substring 0 1 name) + lib.substring 1 100 name) (builtins.elemAt g 1) "${sw}/bin/${name}" (builtins.elemAt g 2) ]} \
          > $out/share/applications/tiny-games-${name}.desktop
      '';
    in ''
      mkdir -p $out/bin $out/share/applications
      ${lib.concatMapStrings one games}
    '';
  };

  # RetroHub starts PS1 games with "duckstation": the Flatpak (mbp-flatpak-apps)
  duckstation = writeShellScriptBin "duckstation" ''
    exec flatpak run org.duckstation.DuckStation "$@"
  '';
}
