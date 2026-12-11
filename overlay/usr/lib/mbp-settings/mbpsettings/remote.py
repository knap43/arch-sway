"""Remote login (SSH), on the Network page: off unless turned on here, and then
only for the keys listed (~/.ssh/authorized_keys); passwords are never accepted."""
import os

from gi.repository import Adw, Gtk

from .common import action_row, button, group, read, root_helper, run

KEYS = os.path.expanduser("~/.ssh/authorized_keys")
VIRTUAL = ("docker", "br-", "veth", "virbr", "vnet", "lxc", "lxd", "podman", "cni", "incus")
KEY_TYPES = ("ssh-ed25519", "ssh-rsa", "ecdsa-sha2-", "sk-ssh-ed25519@", "sk-ecdsa-sha2-")


def unit():
    """The OpenSSH server's unit: sshd.service on Arch, ssh.service on Debian."""
    return "sshd.service" if os.path.exists("/usr/lib/systemd/system/sshd.service") else "ssh.service"


def available():
    """openssh installed, and not on NixOS (there it's services.openssh)."""
    return os.path.exists("/usr/lib/systemd/system/" + unit()) and not os.path.exists("/etc/NIXOS")


def running():
    return run("systemctl", "is-active", unit()).stdout.strip() == "active"


def addresses():
    """This computer's IPv4 addresses on the network (not containers' and VMs' bridges)."""
    out = run("ip", "-4", "-o", "addr", "show", "scope", "global").stdout
    return [f[3].split("/")[0] for f in (line.split() for line in out.splitlines())
            if len(f) > 3 and not f[1].startswith(VIRTUAL)]


def keys():
    return [k for k in read(KEYS).splitlines() if k.strip() and not k.lstrip().startswith("#")]


def valid_key(line):
    """TYPE KEY [comment], or OPTIONS TYPE KEY [comment]."""
    parts = line.split()
    return any(i + 1 < len(parts) and parts[i].startswith(KEY_TYPES) for i in (0, 1))


def save_keys(text):
    os.makedirs(os.path.dirname(KEYS), mode=0o700, exist_ok=True)
    os.chmod(os.path.dirname(KEYS), 0o700)
    tmp = KEYS + ".new"
    fd = os.open(tmp, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    with os.fdopen(fd, "w") as f:
        f.write(text.strip() + "\n" if text.strip() else "")
    os.replace(tmp, KEYS)


def remote_group(p, win):
    if not available():
        return
    g = group(p, "Remote login (SSH)",
              "Lets the computers whose keys are listed log in to this one from the network, "
              "in a terminal. Passwords are never accepted.")
    switch = Adw.SwitchRow(title="Allow remote login", active=running())
    keys_row = action_row("Allowed keys")
    keys_row.add_suffix(button("Edit…", css=(), on_click=lambda: edit_keys(win, refresh)))
    state = {"reverting": False}

    def refresh():
        user = os.environ.get("USER") or os.getlogin()
        if switch.get_active():
            where = addresses()
            switch.set_subtitle("ssh " + "  or  ".join(f"{user}@{a}" for a in where) if where
                                else "On; not connected to a network")
        else:
            switch.set_subtitle("Off · asks for your password to change")
        n = len(keys())
        keys_row.set_subtitle(f"{n} key{'s' if n != 1 else ''} in ~/.ssh/authorized_keys" if n
                              else "None yet: nobody can log in until you add a key")

    def toggled(row, _):
        if state["reverting"]:
            return
        on = row.get_active()

        def done(res):
            if res.returncode == 0:
                win.toast("Remote login on" if on else "Remote login off")
            else:
                state["reverting"] = True
                row.set_active(not on)
                state["reverting"] = False
                win.toast("Not changed" + (": " + res.stderr.strip() if res.stderr.strip() else ""))
            refresh()
        root_helper("ssh", "on" if on else "off", done=done)
    switch.connect("notify::active", toggled)
    g.add(switch)
    g.add(keys_row)
    refresh()


def edit_keys(win, refresh):
    dialog = Adw.AlertDialog(heading="Allowed keys",
                             body="One public key per line, as in a .pub file (ssh-ed25519 AAAA… name). "
                                  "On the other computer: cat ~/.ssh/id_ed25519.pub")
    view = Gtk.TextView(monospace=True, wrap_mode=Gtk.WrapMode.CHAR, top_margin=8, bottom_margin=8,
                        left_margin=8, right_margin=8)
    view.get_buffer().set_text(read(KEYS))
    scroll = Gtk.ScrolledWindow(child=view, min_content_height=160, min_content_width=480)
    scroll.add_css_class("card")
    dialog.set_extra_child(scroll)
    dialog.add_response("cancel", "Cancel")
    dialog.add_response("save", "Save")
    dialog.set_response_appearance("save", Adw.ResponseAppearance.SUGGESTED)
    dialog.set_close_response("cancel")

    def response(d, r):
        if r != "save":
            return
        buf = view.get_buffer()
        text = buf.get_text(buf.get_start_iter(), buf.get_end_iter(), False)
        bad = [k for k in text.splitlines() if k.strip() and not k.lstrip().startswith("#") and not valid_key(k)]
        if bad:
            win.toast("Not saved: not a public key: " + bad[0][:40])
            return
        try:
            save_keys(text)
            win.toast("Keys saved")
        except OSError as e:
            win.toast(f"Not saved: {e.strerror}")
        refresh()
    dialog.connect("response", response)
    dialog.present(win)
