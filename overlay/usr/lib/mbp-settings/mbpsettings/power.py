"""Power: battery, idle (lock, screen off, suspend) and what the lid does."""
import glob
import os

from gi.repository import Adw, GLib, Gtk

from .common import action_row, combo_row, group, page, read, root_helper, spin_row, switch_row

LID_CONF = "/etc/systemd/logind.conf.d/50-mbp-lid.conf"
LID = [("suspend", "Suspend"), ("lock", "Lock the screen"), ("ignore", "Nothing"), ("poweroff", "Power off")]
LIMITS = [("100", "Full (no limit)"), ("95", "95%"), ("90", "90%"), ("80", "80%"), ("60", "60%")]

APPLE_LIMITS = [("100", "Full (no limit)"), ("80", "80%")]     # all TLP takes on Apple Silicon


def batteries():
    """The batteries' sysfs folders; Apple Silicon's is called macsmc-battery."""
    return sorted(glob.glob("/sys/class/power_supply/BAT*") + glob.glob("/sys/class/power_supply/macsmc-battery"))


def battery():
    for d in batteries():
        def num(*names):
            for n in names:
                v = read(f"{d}/{n}")
                if v.lstrip("-").isdigit():
                    return int(v)
            return None
        now, full, design = num("energy_now", "charge_now"), num("energy_full", "charge_full"), \
            num("energy_full_design", "charge_full_design")
        power = num("power_now", "current_now")
        return {"capacity": num("capacity"), "status": read(f"{d}/status"), "now": now, "full": full,
                "design": design, "power": power, "unit": "W" if read(f"{d}/energy_now") else "A"}
    return None


def lid_action():
    for line in read(LID_CONF).splitlines():
        if line.startswith("HandleLidSwitch="):
            return line.split("=", 1)[1].strip()
    return "suspend"


def charge_limit():
    """The charge limit the firmware applies now, or None if it can't limit charging."""
    for d in batteries():
        f = f"{d}/charge_control_end_threshold"
        if os.path.exists(f):
            v = read(f)
            return v if v.isdigit() else "100"
    return None


def root_combo(win, title, subtitle, options, current, command, saved):
    """A combo row whose change is made by the root helper; it goes back if that fails."""
    row = Adw.ComboRow(title=title, subtitle=subtitle)
    row.set_model(Gtk.StringList.new([label for _, label in options]))
    keys = [k for k, _ in options]
    row.set_selected(keys.index(current) if current in keys else 0)
    state = {"value": row.get_selected(), "reverting": False}

    def changed(r, _):
        if state["reverting"]:
            return

        def done(res):
            if res.returncode == 0:
                state["value"] = r.get_selected()
                win.toast(saved)
            else:
                state["reverting"] = True
                r.set_selected(state["value"])
                state["reverting"] = False
                win.toast("Not changed" + (": " + res.stderr.strip() if res.stderr.strip() else ""))
        root_helper(command, keys[r.get_selected()], done=done)
    row.connect("notify::selected", changed)
    return row


def power(win, conf):
    p = page("Power", "battery-symbolic")
    bat = battery()
    if bat:
        g = group(p, "Battery")
        charge = action_row("Charge")
        health = action_row("Health")
        draw = action_row("Power draw")
        for r in (charge, health, draw):
            g.add(r)

        def update():
            b = battery()
            if not b:
                return True
            state = {"Charging": "charging", "Discharging": "on battery", "Full": "full",
                     "Not charging": "plugged in, not charging"}.get(b["status"], b["status"].lower())
            left = ""
            if b["power"] and b["now"] is not None and b["status"] in ("Discharging", "Charging"):
                hours = (b["now"] if b["status"] == "Discharging" else (b["full"] or 0) - b["now"]) / b["power"]
                left = f" · {int(hours)} h {int(hours * 60) % 60} min {'left' if b['status'] == 'Discharging' else 'to full'}"
            charge.set_subtitle(f"{b['capacity']}% · {state}{left}")
            if b["full"] and b["design"]:
                health.set_subtitle(f"{round(100 * b['full'] / b['design'])}% of its original capacity")
            else:
                health.set_visible(False)
            if b["power"] and b["unit"] == "W":
                draw.set_subtitle(f"{b['power'] / 1e6:.1f} W")
            else:
                draw.set_visible(False)
            return True
        limit = charge_limit()
        if limit is not None:
            limits = APPLE_LIMITS if batteries()[0].endswith("macsmc-battery") else LIMITS
            options = limits if limit in dict(limits) else limits + [(limit, f"{limit}%")]
            g.add(root_combo(win, "Limit charge to",
                             "Stopping short of full makes the battery last more years · asks for your password",
                             options, limit, "charge-limit", "Charge limit saved"))
        update()
        src = GLib.timeout_add_seconds(10, update)
        p.connect("destroy", lambda *_: GLib.source_remove(src))

    g = group(p, "When idle", "Minutes without using the keyboard or mouse; 0 means never.")
    g.add(spin_row(conf, "LOCK_MIN", "Lock the screen after"))
    g.add(spin_row(conf, "SCREEN_OFF_MIN", "Turn the screen off after"))
    g.add(spin_row(conf, "SUSPEND_MIN", "Suspend after"))
    g.add(combo_row(conf, "SUSPEND_WHEN", {"battery": "Only on battery", "always": "Always", "never": "Never"},
                    "Suspend when idle"))
    g.add(switch_row(conf, "LOCK_ON_SUSPEND"))

    g = group(p, "Lid")
    lid = root_combo(win, "When the lid is closed", "Asks for your password to change", LID, lid_action(),
                     "lid", "Lid setting saved")
    g.add(lid)
    return p
