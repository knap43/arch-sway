# Start sway automatically after logging in on tty1.
# mini: the GMA 3150 only has OpenGL ES 2. GTK 4 draws with cairo, and if sway
# can't start with GL it starts again drawing in software (pixman), and keeps
# doing so from then on (remove ~/.cache/mbp/pixman to try GL again).
if status is-login; and test -z "$WAYLAND_DISPLAY"; and test (tty) = /dev/tty1
    mbp-conf generate    # the desktop settings, for this machine
    set -gx GSK_RENDERER cairo
    set -l marker ~/.cache/mbp/pixman
    if not test -e $marker
        set -l started (date +%s)
        sway; and exit
        # Failed within seconds: GL, not a crash later on
        if test (math (date +%s) - $started) -lt 15
            mkdir -p (path dirname $marker); and touch $marker
        end
    end
    test -e $marker; and WLR_RENDERER=pixman sway; and exit
end
