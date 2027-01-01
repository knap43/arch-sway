# Start sway automatically after logging in on tty1.
# mini: the GMA 3150 only has OpenGL ES 2. GTK 4 draws with cairo, and if sway
# can't start with GL it starts again drawing in software (pixman), and keeps
# doing so from then on (remove ~/.cache/mbp/pixman to try GL again).
# The session's messages go to the journal (journalctl -t sway), not over the
# console; once sway has run, its end (logging out, or a crash) ends the login
# too, back to the login prompt.
if status is-login; and test -z "$WAYLAND_DISPLAY"; and test (tty) = /dev/tty1
    mbp-conf generate    # the desktop settings, for this machine
    set -gx QT_QPA_PLATFORMTHEME xdgdesktopportal    # Qt programs' file choosers: Thunar (mbp-portal)
    set -gx GSK_RENDERER cairo
    set -l marker ~/.cache/mbp/pixman
    if not test -e $marker
        set -l started (date +%s)
        systemd-cat -t sway sway; and exit
        # Failed within seconds: GL, not a crash later on
        if test (math (date +%s) - $started) -lt 15
            mkdir -p (path dirname $marker); and touch $marker
        else
            exit
        end
    end
    set -l started (date +%s)
    WLR_RENDERER=pixman systemd-cat -t sway sway; and exit
    test (math (date +%s) - $started) -ge 15; and exit
    echo "sway didn't start: journalctl -t sway -b shows why"
end
