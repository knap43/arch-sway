"""Keyboard shortcuts that can be changed in Settings, and the user's own.

Plain Python with no GTK import: Settings edits them, and mbp-conf loads this
file to write each compositor's bindings (sway-binds.conf, mango-binds.conf)
and the cheat sheet reads it to show the current keys.

A shortcut is written "Mod+Shift+q": modifiers (Mod, Ctrl, Alt, Shift) and an
xkb key name, the key as it is on a US keyboard ("slash", not "question").
Mod is the Super key: ⌘ on the MacBook, Alt on a PC keyboard (they're swapped).

Only changes are stored, in ~/.config/mbp/shortcuts.conf:

    terminal = Mod+Return              one or more shortcuts, comma-separated
    lock =                             no shortcut at all
    custom = Mod+Shift+t | foot btop   your own: shortcut | command
"""

import os

FLAVOURS = ("sway", "mango")
MODS = ("Mod", "Ctrl", "Alt", "Shift")


class Action:
    def __init__(self, id, group, label, default, sway=None, mango=None, defaults=None):
        self.id, self.group, self.label = id, group, label
        self.default = default                  # [shortcut, ...]
        self.defaults = defaults or {}          # flavour -> [shortcut, ...], where it differs
        self.sway, self.mango = sway, mango     # the command; None: not in that flavour

    def available(self, flavour):
        return {"sway": self.sway, "mango": self.mango}[flavour] is not None

    def default_for(self, flavour):
        return list(self.defaults.get(flavour, self.default))


CLIP = 'cliphist list | fuzzel --dmenu --prompt "Clipboard: " | cliphist decode | wl-copy'
BROWSER = "mbp-browser"   # the default browser (Zen; LibreWolf in the mini edition)

ACTIONS = [
    # in the folder Thunar shows, when it's focused (mbp-terminal)
    Action("terminal", "Apps", "Terminal", ["Mod+d"], "exec mbp-terminal", "spawn,mbp-terminal"),
    Action("launcher", "Apps", "App launcher", ["Mod+space", "Mod+q"], "exec $menu", "spawn,fuzzel",
           defaults={"mango": ["Mod+q"]}),                    # Mango: Mod+Space is the overview
    # the default file manager (Settings → Default apps → Files)
    Action("files", "Apps", "Files", ["Mod+e"], "exec mbp-files", "spawn,mbp-files"),
    Action("browser", "Apps", "Web browser", ["Mod+b"], f"exec {BROWSER}", f"spawn,{BROWSER}"),
    Action("clipboard", "Apps", "Clipboard history", ["Mod+v"], f"exec {CLIP}", f"spawn_shell,{CLIP}"),
    Action("settings", "Apps", "Settings", [], "exec mbp-settings", "spawn,mbp-settings"),

    Action("close", "Windows", "Close window", ["Mod+w"], "kill", "killclient"),
    Action("next_window", "Windows", "Next window on this workspace", ["Mod+Tab"], "focus next", "focusstack,next"),
    # the previous / next tab when tabbed
    Action("prev_tab", "Windows", "Previous window or tab", ["Mod+z", "Mod+semicolon"], "focus prev", "focusstack,prev"),
    Action("next_tab", "Windows", "Next window or tab", ["Mod+x", "Mod+apostrophe"], "focus next", "focusstack,next"),
    # swaps places with the neighbour (in the scroller: moves along the row)
    Action("move_left", "Windows", "Move the window left", ["Mod+Shift+z", "Mod+Shift+semicolon"],
           "move left", "move_client,left"),
    Action("move_right", "Windows", "Move the window right", ["Mod+Shift+x", "Mod+Shift+apostrophe"],
           "move right", "move_client,right"),
    Action("layout_menu", "Windows", "Choose the layout: tiled, tabbed, floating (Mango: scrolling)", ["Mod+Shift+c"],
           "exec mbp-layout menu", "spawn,mbp-layout menu"),
    Action("layout_cycle", "Windows", "Next layout for this workspace", ["Mod+c"],
           "exec mbp-layout cycle", "spawn,mbp-layout cycle"),
    Action("other_monitor", "Windows", "Focus the other display", ["Mod+o"],
           "exec mbp-layout monitor", "spawn,mbp-layout monitor"),
    Action("to_other_monitor", "Windows", "Move the window to the other display", ["Mod+Shift+o"],
           "exec mbp-layout monitor move", "spawn,mbp-layout monitor move"),
    Action("layout_floating", "Windows", "Floating layout for this workspace", [],
           "exec mbp-layout floating", "spawn,mbp-layout floating"),
    Action("layout_tabbed", "Windows", "Tabbed layout for this workspace", [],
           "exec mbp-layout tabbed", "spawn,mbp-layout tabbed"),
    Action("layout_tiled", "Windows", "Tiled layout for this workspace", [],
           "exec mbp-layout tiled", "spawn,mbp-layout tiled"),
    Action("layout_scrolling", "Windows", "Scrolling layout for this workspace", [],
           None, "spawn,mbp-layout scrolling"),
    Action("layout_toggle", "Windows", "Switch tabbed ⇄ tiled", [],
           "layout toggle tabbed split", "spawn,mbp-layout toggle"),
    Action("fullscreen", "Windows", "Fullscreen", ["Mod+f"], "fullscreen", "togglefullscreen"),
    Action("float", "Windows", "Float or tile the window", ["Mod+Shift+f"], "floating toggle", "togglefloating"),
    Action("float_all", "Windows", "Floating mode for this workspace (new windows float too)", [],
           "exec mbp-layout float", "spawn,mbp-layout float"),
    Action("left_half", "Windows", "Window to the left half", ["Mod+Return"], "exec sway-layout left-half", "zoom"),
    Action("cycle_windows", "Windows", "Cycle through every window", ["Mod+Shift+Tab"],
           "exec sway-cycle-windows", None),
    Action("overview", "Windows", "Overview of the workspaces", ["Mod+space"], None, "toggleworkspaceoverview,occupied"),
    Action("window_overview", "Windows", "Overview of this workspace's windows", ["Mod+Shift+q"], None, "toggleoverview,1"),
    Action("scratchpad_move", "Windows", "Stash the window (scratchpad), or bring a shown one back out",
           ["Mod+Shift+m"], "exec mbp-layout stash", "stash"),
    Action("scratchpad_show", "Windows", "Show stashed windows", ["Mod+m"], "scratchpad show", "toggle_scratchpad"),
    Action("resize_mode", "Windows", "Resize mode", ["Mod+r"], 'mode "resize"', "setkeymode,resize"),

    # for any player (playerctl); the volume with a popup bar, like the volume keys
    Action("play_pause", "Media", "Play or pause", ["Mod+p"], "exec playerctl play-pause", "spawn,playerctl play-pause"),
    Action("previous", "Media", "Previous track", ["Mod+bracketleft"], "exec playerctl previous", "spawn,playerctl previous"),
    Action("next", "Media", "Next track", ["Mod+bracketright"], "exec playerctl next", "spawn,playerctl next"),
    Action("volume_up", "Media", "Volume up", ["Mod+equal"], "exec mbp-osd volume up", "spawn,mbp-osd volume up"),
    Action("volume_down", "Media", "Volume down", ["Mod+minus"], "exec mbp-osd volume down", "spawn,mbp-osd volume down"),
    Action("mute", "Media", "Mute or unmute", ["Mod+0"], "exec mbp-osd volume mute", "spawn,mbp-osd volume mute"),

    Action("cheatsheet", "System", "Shortcuts cheat sheet", ["Mod+slash"],
           "exec mbp-shortcuts --toggle", "spawn,mbp-shortcuts --toggle"),
    Action("screenshot", "System", "Screenshot of an area", ["Mod+Ctrl+s"], "exec mbp-screenshot", "spawn,mbp-screenshot"),
    Action("screenshot_full", "System", "Screenshot of the screen", ["Mod+Ctrl+Shift+s"],
           "exec mbp-screenshot --full", "spawn,mbp-screenshot --full"),
    Action("power_menu", "System", "Power menu", ["Mod+Escape"],
           "exec mbp-power-menu", "spawn,mbp-power-menu"),
    Action("processes", "System", "Quit a stuck program", ["Mod+Ctrl+Escape"],
           "exec mbp-processes --toggle", "spawn,mbp-processes --toggle"),
    # Backspace too: the MacBook has no Delete key of its own
    Action("eject", "System", "Eject an external drive", ["Mod+Delete", "Mod+BackSpace"],
           "exec mbp-drives eject", "spawn,mbp-drives eject"),
    Action("lock", "System", "Lock the screen", [], "exec mbp-lock", "spawn,mbp-lock"),
    Action("theme", "System", "Switch theme", ["Mod+t"], "exec mbp-theme", "spawn,mbp-theme"),
    Action("nightlight", "System", "Night light on or off", ["Mod+n"],
           "exec mbp-nightlight toggle", "spawn,mbp-nightlight toggle"),
    Action("reload", "System", "Reload the desktop", ["Mod+Shift+r"], "reload", "reload_config"),
]
BY_ID = {a.id: a for a in ACTIONS}

# The keys that stay fixed (focus, move, resize, workspaces, layouts): a new
# shortcut can't take them. Name, then the shortcuts.
_dirs = [("h", "Left"), ("j", "Down"), ("k", "Up"), ("l", "Right")]
FIXED = [
    ("Resize the window", [f"Mod+{k}" for k, _ in _dirs]),
    ("Focus", [f"Mod+{a}" for _, a in _dirs]),
    ("Move the window", [f"Mod+Shift+{k}" for k, _ in _dirs] + [f"Mod+Shift+{a}" for _, a in _dirs]),
    ("Workspaces", [f"Mod+{n}" for n in "123456789"] + [f"Mod+Shift+{n}" for n in "1234567890"]),
    ("Workspace left / right", ["Mod+a", "Mod+s", "Mod+Shift+a", "Mod+Shift+s"]),
    ("Layouts", ["Mod+backslash"]),
    ("Focus floating ⇄ tiled", ["Mod+Shift+space"]),
]
# Leaves the capture mode Settings uses while you press a new shortcut, in case
# Settings goes away mid-way. Outside that mode it's "Quit a stuck program"'s, and
# can't be given to anything else (the capture can't see it pressed).
ESCAPE_HATCH = "Mod+Ctrl+Escape"


# ---- shortcuts as text ---------------------------------------------------------
def normalize(text):
    """'shift+mod+Q' -> 'Mod+Shift+q'; None if it isn't a shortcut."""
    parts = [p.strip() for p in text.split("+")]
    if not parts or not parts[-1]:
        return None
    key, mods = parts[-1], set()
    for p in parts[:-1]:
        name = {"super": "Mod", "mod4": "Mod", "control": "Ctrl", "mod1": "Alt"}.get(p.lower(), p.capitalize())
        if name not in MODS:
            return None
        mods.add(name)
    if len(key) == 1:
        key = key.lower()
    return "+".join([m for m in MODS if m in mods] + [key])


def split(shortcut):
    parts = shortcut.split("+")
    return parts[:-1], parts[-1]


LABELS = {"Mod": "⌘", "Ctrl": "Ctrl", "Alt": "Alt", "Shift": "⇧"}
KEY_LABELS = {"space": "Space", "Return": "Enter", "Escape": "Esc", "slash": "/", "backslash": "\\",
              "grave": "`", "minus": "-", "equal": "=", "comma": ",", "period": ".", "semicolon": ";",
              "apostrophe": "'", "bracketleft": "[", "bracketright": "]", "Tab": "Tab", "BackSpace": "Backspace",
              "Left": "←", "Right": "→", "Up": "↑", "Down": "↓", "Print": "Print", "Delete": "Delete"}


def label(shortcut):
    """'Mod+Shift+slash' -> '⌘ ⇧ /', as the README and cheat sheet write keys."""
    mods, key = split(shortcut)
    key = KEY_LABELS.get(key, key.upper() if len(key) == 1 else key)
    return " ".join([LABELS[m] for m in mods] + [key])


# ---- the file --------------------------------------------------------------------
def path():
    base = os.environ.get("XDG_CONFIG_HOME") or os.path.join(os.path.expanduser("~"), ".config")
    return os.path.join(base, "mbp", "shortcuts.conf")


def load(file=None):
    """(changes, custom): {action id: [shortcut]}, [(shortcut, command)]."""
    changes, custom = {}, []
    try:
        lines = open(file or path(), encoding="utf-8").read().splitlines()
    except OSError:
        return changes, custom
    for line in lines:
        line = line.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        name, value = (s.strip() for s in line.split("=", 1))
        if name == "custom":
            keys, _, command = value.partition("|")
            keys, command = normalize(keys), command.strip()
            if keys and command:
                custom.append((keys, command))
        elif name in BY_ID:
            changes[name] = [k for k in (normalize(v) for v in value.split(",") if v.strip()) if k]
    return changes, custom


def save(changes, custom, file=None):
    file = file or path()
    os.makedirs(os.path.dirname(file), exist_ok=True)
    out = ["# Keyboard shortcuts changed in Settings (Settings → Keyboard shortcuts).",
           "# Everything not listed keeps its default. See shortcuts.py in mbp-settings.", ""]
    for a in ACTIONS:
        if a.id in changes:
            out.append(f"{a.id} = {', '.join(changes[a.id])}")
    for keys, command in custom:
        out.append(f"custom = {keys} | {command}")
    with open(file + ".tmp", "w", encoding="utf-8") as f:
        f.write("\n".join(out) + "\n")
    os.replace(file + ".tmp", file)


def current(flavour, changes=None, custom=None):
    """[(action, [shortcut])] for the actions this flavour has, and the custom list."""
    if changes is None:
        changes, custom = load()
    rows = [(a, changes.get(a.id, a.default_for(flavour))) for a in ACTIONS if a.available(flavour)]
    return rows, custom or []


def owner(shortcut, flavour, changes, custom, skip=None):
    """Who has this shortcut: ("action", Action) / ("custom", index) / ("fixed", name) / None.
    skip: ("action", id) or ("custom", index), the one being edited."""
    rows, custom = current(flavour, changes, custom)
    for a, keys in rows:
        if shortcut in keys and skip != ("action", a.id):
            return ("action", a)
    for i, (keys, _) in enumerate(custom):
        if keys == shortcut and skip != ("custom", i):
            return ("custom", i)
    for name, keys in FIXED:
        if shortcut in keys:
            return ("fixed", name)
    if shortcut == ESCAPE_HATCH:
        return ("fixed", "Leaving the shortcut capture")
    return None


# ---- each compositor's bindings ------------------------------------------------------
def _sway_keys(s):
    mods, key = split(s)
    names = {"Mod": "$mod", "Ctrl": "Ctrl", "Alt": "Mod1", "Shift": "Shift"}
    return "+".join([names[m] for m in mods] + [key])


def _mango_keys(s):
    mods, key = split(s)
    names = {"Mod": "SUPER", "Ctrl": "CTRL", "Alt": "ALT", "Shift": "SHIFT"}
    return ("+".join(names[m] for m in mods) or "NONE") + "," + key


HEADER = "Generated by mbp-conf from Settings → Keyboard shortcuts; edits here are overwritten"


def sway_binds(changes=None, custom=None):
    rows, custom = current("sway", changes, custom)
    out = [f"# {HEADER}", "bindsym --to-code {"]
    for a, keys in rows:
        out += [f"    {_sway_keys(k)} {a.sway}" for k in keys]
    for keys, command in custom:
        # Quoted, so a ; or , in it isn't read as the start of another sway command
        quoted = command.replace("\\", "\\\\").replace('"', '\\"')
        out.append(f'    {_sway_keys(keys)} exec "{quoted}"')
    out += ["}", "",
            "# Settings switches to this mode while you press a new shortcut, so the",
            f"# keys reach it; {label(ESCAPE_HATCH)} leaves it should Settings go away.",
            'mode "mbp-capture" {',
            f"    bindsym --to-code {_sway_keys(ESCAPE_HATCH)} mode default",
            "}", ""]
    return "\n".join(out)


def _mango_has_stash():
    """Whether our Mango is 0.19.15-8 or later, which knows stash (older ones:
    minimized, which only stashes)."""
    import subprocess
    have = subprocess.run(["pacman", "-Q", "mangowm-mbp"], capture_output=True, text=True).stdout.split()
    if len(have) != 2:
        return False
    r = subprocess.run(["vercmp", have[1], "0.19.15-8"], capture_output=True, text=True).stdout.strip()
    return r.lstrip("-").isdigit() and int(r) >= 0


def mango_binds(changes=None, custom=None):
    rows, custom = current("mango", changes, custom)
    stash = _mango_has_stash()
    cmd = lambda a: "minimized" if a.mango == "stash" and not stash else a.mango
    out = [f"# {HEADER}"]
    for a, keys in rows:
        out += [f"bind={_mango_keys(k)},{cmd(a)}" for k in keys]
    for keys, command in custom:
        out.append(f"bind={_mango_keys(keys)},spawn_shell,{command}")
    # The same in the overview's key mode (see mango/config.conf)
    out += ["", "# The same while the overview is open (its key mode: see mango/config.conf)",
            "key_mode=overview"]
    out += [f"bind={_mango_keys(k)},{cmd(a)}" for a, keys in rows for k in keys]
    out += [f"bind={_mango_keys(keys)},spawn_shell,{command}" for keys, command in custom]
    out.append("key_mode=default")
    out += ["",
            "# Settings switches to this mode while you press a new shortcut, so the",
            f"# keys reach it; {label(ESCAPE_HATCH)} leaves it should Settings go away.",
            "key_mode=mbp-capture",
            f"bind={_mango_keys(ESCAPE_HATCH)},setkeymode,default",
            "key_mode=default", ""]
    return "\n".join(out)


def capture_mode(flavour, on):
    """The command that turns the capture mode on or off in this compositor."""
    if flavour == "sway":
        return ["swaymsg", "mode", "mbp-capture" if on else "default"]
    if flavour == "mango":
        return ["mmsg", "dispatch", f"setkeymode,{'mbp-capture' if on else 'default'}"]
    return None
