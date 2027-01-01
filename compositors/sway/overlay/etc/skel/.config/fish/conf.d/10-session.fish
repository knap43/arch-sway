# Start sway automatically after logging in on tty1.
# The session's messages go to the journal (journalctl -t sway), not over the
# console; once sway has run, its end (logging out, or a crash) ends the login
# too, back to the login prompt.
if status is-login; and test -z "$WAYLAND_DISPLAY"; and test (tty) = /dev/tty1
    mbp-conf generate    # the desktop settings, for this machine
    set -gx QT_QPA_PLATFORMTHEME xdgdesktopportal    # Qt programs' file choosers: Thunar (mbp-portal)
    set -l started (date +%s)
    systemd-cat -t sway sway; and exit
    test (math (date +%s) - $started) -ge 15; and exit
    echo "sway didn't start: journalctl -t sway -b shows why"
end
