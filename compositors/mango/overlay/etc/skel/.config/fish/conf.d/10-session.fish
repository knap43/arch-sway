# Start Mango automatically after logging in on tty1.
# The session's messages go to the journal (journalctl -t mango), not over the
# console; once Mango has run, its end (logging out, or a crash) ends the login
# too, back to the login prompt.
if status is-login; and test -z "$WAYLAND_DISPLAY"; and test (tty) = /dev/tty1
    mbp-conf generate    # the desktop settings, for this machine
    set -l started (date +%s)
    systemd-cat -t mango mango; and exit
    test (math (date +%s) - $started) -ge 15; and exit
    echo "Mango didn't start: journalctl -t mango -b shows why"
end
