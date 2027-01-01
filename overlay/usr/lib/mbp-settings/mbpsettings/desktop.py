"""Pages backed by the desktop settings: keyboard, mouse, appearance, windows,
notifications."""
import json
import os

from gi.repository import Adw, Gdk, Gio, GLib, Gtk, Pango

from .common import (action_row, button, combo_row, compositor, entry_row, group, page, run, run_async,
                     scale_row, spawn, spin_row, switch_row)

FX_NOTE = "Mango only; sway (the mini) has no such effects."


# ---- Keyboard ----------------------------------------------------------------
def keyboard(win, conf):
    p = page("Keyboard", "input-keyboard-symbolic")
    g = group(p, "Layouts", "The key just left of ⌘ plus Shift switches between them: "
                            "Win + Shift on a PC keyboard, Option + Shift on a Mac.")
    g.add(entry_row(conf, "LAYOUTS", "Layouts (comma-separated, e.g. us,ru)"))

    g = group(p, "Keys")
    g.add(combo_row(conf, "SWAP_ALT_WIN", {"auto": "Automatic", "on": "Always", "off": "Never"},
                    subtitle="Puts ⌘ (Super) next to the space bar. Automatic: on PC keyboards, not on a Mac."))
    g.add(switch_row(conf, "SWAP_CAPS_ESC"))

    g = group(p, "Key repeat")
    g.add(spin_row(conf, "REPEAT_DELAY", "Delay before repeating (ms)", step=25))
    g.add(spin_row(conf, "REPEAT_RATE", "Repeats per second"))
    g.add(Adw.EntryRow(title="Type here to try the repeat"))

    g = group(p, "Shortcuts")
    row = action_row("Keyboard shortcuts", "Change them, or add your own", activatable=True)
    row.add_suffix(Gtk.Image(icon_name="go-next-symbolic"))
    row.connect("activated", lambda *_: win.show_panel("shortcuts"))
    g.add(row)
    row = action_row("Cheat sheet", "Every shortcut for this desktop (also ⌘/ anywhere)", activatable=True)
    row.add_suffix(Gtk.Image(icon_name="go-next-symbolic"))
    row.connect("activated", lambda *_: spawn("mbp-shortcuts", "--toggle"))
    g.add(row)
    return p


# ---- Mouse & touchpad --------------------------------------------------------
def mouse(win, conf):
    p = page("Mouse & touchpad", "input-mouse-symbolic")
    g = group(p, "Pointer")
    g.add(scale_row(conf, "POINTER_SPEED", "Speed", "Slower to the left, faster to the right",
                    marks=((0, None),)))
    g.add(switch_row(conf, "LEFT_HANDED", "Left-handed", "Swap the left and right buttons"))
    g.add(switch_row(conf, "FOCUS_FOLLOWS_MOUSE", "Focus follows the mouse",
                     "Windows take the keyboard when the pointer moves over them"))
    g.add(spin_row(conf, "HIDE_CURSOR_SEC", "Hide the pointer when idle", "After this many seconds; 0 never hides it"))
    g.add(switch_row(conf, "HIDE_CURSOR_TYPING", "Hide the pointer while typing", "It comes back when the mouse moves"))
    g = group(p, "Touchpad")
    g.add(switch_row(conf, "TAP_TO_CLICK", "Tap to click"))
    g.add(switch_row(conf, "NATURAL_SCROLL", "Natural scrolling", "Content moves with your fingers"))
    g.add(switch_row(conf, "DISABLE_WHILE_TYPING", "Ignore while typing"))
    g.add(switch_row(conf, "SWIPE_WORKSPACES", "Swipe between workspaces",
                     "Three fingers left or right"))
    return p


# ---- Appearance --------------------------------------------------------------
ACCENT_HEX = {"blue": "5e81ac", "teal": "88c0d0", "green": "a3be8c", "yellow": "ebcb8b",
              "orange": "d08770", "red": "bf616a", "purple": "b48ead", "grey": "6b6b6b",
              "everforest": "d3c6aa", "gruvbox": "cdbf9c"}


def appearance(win, conf):
    p = page("Appearance", "preferences-desktop-appearance-symbolic")

    g = group(p, "Style")
    g.add(combo_row(conf, "THEME", {"dark": "Dark", "light": "Light"}, "Light or dark",
                    "Applications, and the light or dark version of the theme: terminal, bar, menus, Thunar"))
    g.add(combo_row(conf, "TEXT_SCALE", {"0.9": "Smaller", "1": "Normal", "1.1": "Larger",
                                         "1.25": "Large", "1.5": "Largest"}, "Text size",
                    "GTK applications"))
    g.add(font_row(conf, "FONT", "Font",
                   "Applications, the bar, menus, notifications, the lock screen and the app launcher"))
    g.add(font_row(conf, "TERMINAL_FONT", "Terminal font", "New terminals; monospaced fonts only",
                   monospace=True))
    for row in theme_rows(win, conf):
        g.add(row)
    g.add(accent_row(win, conf))
    g.add(colour_row(conf, "BG_COLOUR", "background", "Background colour",
                     "The terminal, the bar and menus"))
    g.add(colour_row(conf, "FG_COLOUR", "foreground", "Text colour",
                     "The terminal, the bar and menus"))
    g.add(combo_row(conf, "POINTER", {"crosshair": "Crosshair", "arrow": "Arrow"}, "Pointer",
                    "Crosshair: a thin cross in the accent colour; the text bar, hands and resize arrows stay as they are"))
    g.add(switch_row(conf, "MONO_ICONS", "Flat folder and file icons",
                     "Plain shapes in the colours above, file types as labels (PDF, MP3); off: the usual colourful ones"))
    g.add(combo_row(conf, "TERMINAL_OPACITY", {"1": "Opaque", "0.95": "95%", "0.9": "90%", "0.85": "85%",
                                               "0.8": "80%", "0.7": "70%"},
                    "Terminal, menu and bar opacity",
                    "The background of the terminal, menus (launcher, power menu...) and the bar; text stays solid"))

    g = group(p, "Windows")
    g.add(spin_row(conf, "BORDER_WIDTH", "Border width (px)"))
    if compositor() == "mango":           # only our Mango draws it (pkgbuilds/mangowm-mbp)
        g.add(combo_row(conf, "BORDER_RING", {"off": "Off", "outside": "Outside", "inside": "Inside"},
                        "Double border",
                        "A second ring in the background colour: around the border, or between it and the window"))
        ring_width = spin_row(conf, "BORDER_RING_WIDTH", "Second ring width (px)", "Added to the border width")
        ring_width.set_sensitive(conf.get("BORDER_RING") != "off")
        conf.on_change("BORDER_RING", lambda value: ring_width.set_sensitive(value != "off"))
        g.add(ring_width)
    g.add(spin_row(conf, "GAPS", "Gaps (px)",
                   "Between windows, at the screen's edges and around the bar's islands, in every layout"))

    g = group(p, "Effects", FX_NOTE + " They cost GPU time on older laptops.")
    g.add(spin_row(conf, "ROUNDING", "Rounded corners (px)"))
    g.add(switch_row(conf, "ANIMATIONS", "Animations",
                     "Windows, and border colours fade as focus changes; menus and the launcher appear at once"))
    g.add(switch_row(conf, "SHADOWS", "Shadows", "Under windows, the bar's islands and the volume popup; in Mango also menus"))
    g.add(switch_row(conf, "BLUR", "Blur", "Behind see-through windows, such as a translucent terminal"
                     + ("; with Shadows on too, the bar and the volume popup are solid" if compositor() == "mango" else "")))
    strength = combo_row(conf, "BLUR_STRENGTH", {"light": "Light", "medium": "Medium", "strong": "Strong"},
                         "Blur strength", "Stronger takes more GPU time")
    strength.set_sensitive(conf.get("BLUR") == "on")
    conf.on_change("BLUR", lambda value: strength.set_sensitive(value == "on"))
    g.add(strength)
    return p


def wallpaper(win, conf):
    p = page("Wallpaper", "preferences-desktop-wallpaper-symbolic")
    g = group(p, "Wallpaper")
    g.add(wallpaper_folders_row(win, conf))
    g.add(wallpaper_chooser(win, conf))
    p.add_css_class("wallpaper-page")
    drop = Gtk.DropTarget.new(Gdk.FileList, Gdk.DragAction.COPY)      # anywhere on the page
    drop.connect("drop", lambda t, files, x, y: add_wallpapers(win, conf, [f.get_path() for f in files.get_files()]))
    p.add_controller(drop)
    g.add(switch_row(conf, "LOCK_BLUR", "Blur it on the lock screen",
                     "A blurred copy behind the clock; off: the wallpaper, dimmed"))
    return p


THEME_LABELS = {"default": "Classic", "everforest": "Everforest", "gruvbox": "Gruvbox"}


PICTURE_THEMES = os.path.join(os.environ.get("XDG_CONFIG_HOME", os.path.expanduser("~/.config")), "mbp", "themes")


def theme_list(conf):
    """[(name, label)] of every theme, the ones made from pictures too (mbp-conf theme)."""
    themes = []
    for line in run("mbp-conf", "theme").stdout.splitlines():
        name, _, label = line.partition("\t")
        if name:
            themes.append((name, label.removesuffix("  (current)")))
    return themes or [(n, THEME_LABELS.get(n, n.capitalize()))
                      for n in conf.spec("COLOUR_THEME").get("choices") or ["gruvbox"]]


def theme_rows(win, conf):
    """Terminal colours, accent and wallpaper at once, as Mod+T does (mbp-conf theme),
    or a theme made from a picture (mbp-conf theme-from); below it, the themes made
    so, each with a button that deletes it (mbp-conf theme-remove)."""
    row = Adw.ComboRow(title="Theme")
    row.set_subtitle("Terminal colours, accent colour and wallpaper together (also ⌘T); "
                     "or make one from a picture")
    mine = Adw.ExpanderRow(title="Your themes")
    names, busy, mine_rows = [], [], []

    def show(name):
        busy.append(1)
        if name in names and row.get_selected() != names.index(name):
            row.set_selected(names.index(name))
        busy.pop()

    def fill():
        busy.append(1)
        themes = theme_list(conf)
        names[:] = [n for n, _ in themes]
        row.set_model(Gtk.StringList.new([label for _, label in themes]))
        show(conf.get("COLOUR_THEME", "gruvbox"))
        busy.pop()
        for r in mine_rows:
            mine.remove(r)
        mine_rows.clear()
        for name, label in themes:
            if os.path.exists(os.path.join(PICTURE_THEMES, name + ".json")):
                r = action_row(label)
                r.add_suffix(button(icon="user-trash-symbolic", tooltip="Delete this theme",
                                    on_click=lambda n=name, l=label: delete(n, l)))
                mine.add_row(r)
                mine_rows.append(r)
        mine.set_subtitle(f"{len(mine_rows)} made from pictures; open to delete them")
        mine.set_visible(bool(mine_rows))

    def working(on):
        row.set_sensitive(not on)
        mine.set_sensitive(not on)

    def finished(message, failed):
        def done(result):
            working(False)
            if result.returncode != 0:
                win.toast(result.stderr.strip().removeprefix("mbp-conf: ") or failed)
            else:
                conf.refresh("COLOUR_THEME", "ACCENT", "WALLPAPER", "BG_COLOUR", "FG_COLOUR")
                win.set_colours()                  # a theme made again keeps its name
                win.set_accent()
                win.toast(message)
            fill()
        return done

    def changed(r, _):
        if busy or r.get_selected() >= len(names):
            return
        name = names[r.get_selected()]
        if name != conf.get("COLOUR_THEME"):
            run_async(["mbp-conf", "theme", name],
                      finished("Theme switched; new terminals use its colours", "Couldn't switch the theme"))

    def make():
        dialog = Gtk.FileDialog(title="Make a theme from a picture")
        filt = Gtk.FileFilter()
        filt.set_name("Images")
        for ext in IMAGE_EXT:
            filt.add_suffix(ext[1:])
        filters = Gio.ListStore.new(Gtk.FileFilter)
        filters.append(filt)
        dialog.set_filters(filters)
        pics = os.path.expanduser("~/Pictures")
        if os.path.isdir(pics):
            dialog.set_initial_folder(Gio.File.new_for_path(pics))

        def chosen(d, res):
            try:
                path = d.open_finish(res).get_path()
            except GLib.Error:
                return
            if path:
                working(True)
                run_async(["mbp-conf", "theme-from", path],
                          finished("Theme made from the picture; new terminals use its colours",
                                   "Couldn't make a theme from that picture"))
        dialog.open(win, None, chosen)

    def delete(name, label):
        working(True)
        run_async(["mbp-conf", "theme-remove", name],
                  finished(f"{label} deleted", "Couldn't delete the theme"))

    row.add_suffix(button(icon="insert-image-symbolic", tooltip="Make a theme from a picture…", on_click=make))
    fill()
    row.connect("notify::selected", changed)
    conf.on_change("COLOUR_THEME", show)
    return row, mine


def colours_in_use():
    """The background, text and accent colours in use (the theme's, or picked), as rrggbb."""
    try:
        return json.loads(run("mbp-conf", "colours").stdout)
    except ValueError:
        return {}


def rgba(hexv):
    c = Gdk.RGBA()
    c.parse("#" + (hexv or "000000"))
    return c


def hex_of(c):
    return "".join(f"{round(x * 255):02x}" for x in (c.red, c.green, c.blue))


def colour_button(title):
    return Gtk.ColorDialogButton(dialog=Gtk.ColorDialog(title=title, with_alpha=False),
                                 valign=Gtk.Align.CENTER)


DEFAULT_FONT = "Go Mono"


def font_row(conf, key, title, subtitle, monospace=False):
    """Any installed font family for KEY (its size: Text size); with
    MONOSPACE, only those whose letters are all one width."""
    row = Adw.ActionRow(title=title, subtitle=subtitle)
    dialog = Gtk.FontDialog(title=title)
    if monospace:
        def is_mono(item):
            family = item if isinstance(item, Pango.FontFamily) else item.get_family()
            return family.is_monospace()
        dialog.set_filter(Gtk.CustomFilter.new(is_mono))
    pick = Gtk.FontDialogButton(dialog=dialog, level=Gtk.FontLevel.FAMILY, valign=Gtk.Align.CENTER,
                                use_font=True)
    reset = button(icon="edit-undo-symbolic", tooltip=f"Back to {DEFAULT_FONT}",
                   on_click=lambda: conf.set(key, DEFAULT_FONT))
    busy = []

    def show(*_):
        busy.append(1)
        pick.set_font_desc(Pango.FontDescription.from_string(conf.get(key) or DEFAULT_FONT))
        reset.set_visible(conf.get(key) not in ("", DEFAULT_FONT))
        busy.pop()

    def picked(b, _):
        desc = b.get_font_desc()
        if not busy and desc and desc.get_family() and not conf.set(key, desc.get_family()):
            show()                      # refused (mbp-conf said why): back to the one in use
    pick.connect("notify::font-desc", picked)
    row.add_suffix(reset)
    row.add_suffix(pick)
    conf.on_change(key, show)
    show()
    return row


def colour_row(conf, key, which, title, subtitle):
    """A colour of your own in place of the theme's (Mod+T or a new theme puts its own back)."""
    row = Adw.ActionRow(title=title, subtitle=subtitle)
    pick = colour_button(title)
    reset = button(icon="edit-undo-symbolic", tooltip="Back to the theme's colour",
                   on_click=lambda: conf.set(key, ""))
    busy = []

    def show(*_):
        busy.append(1)
        own = conf.get(key)
        pick.set_rgba(rgba(own or colours_in_use().get(which)))
        pick.set_tooltip_text(f"#{own} (yours)" if own else "The theme's; click to pick your own")
        reset.set_visible(bool(own))
        busy.pop()

    def picked(b, _):
        if not busy:
            conf.set(key, hex_of(b.get_rgba()))
    pick.connect("notify::rgba", picked)
    row.add_suffix(reset)
    row.add_suffix(pick)
    conf.on_change(key, show)
    conf.on_change("COLOUR_THEME", show)
    show()
    return row


def accent_row(win, conf):
    row = Adw.ActionRow(title="Accent colour")
    row.set_subtitle("Window borders, the active tab, the bar's current workspace, menus' selection")
    box = Gtk.Box(spacing=6, valign=Gtk.Align.CENTER)
    buttons = {}
    for name, hexv in ACCENT_HEX.items():
        b = Gtk.ToggleButton()
        b.set_tooltip_text(name.capitalize())
        b.add_css_class("accent-swatch")
        b.add_css_class(f"swatch-{name}")
        b.set_size_request(26, 26)
        buttons[name] = b
        box.append(b)
    first = None
    for name, b in buttons.items():
        if first:
            b.set_group(first)
        first = first or b
        b.set_active(conf.get("ACCENT") == name)
        b.connect("toggled", lambda btn, n=name: btn.get_active() and (conf.set("ACCENT", n), win.set_accent(n)))
    # Any other colour
    pick = colour_button("Accent colour")
    pick.set_tooltip_text("Pick any colour")
    pick.set_margin_start(6)
    busy = []

    def show(value):
        busy.append(1)
        if value in buttons:
            buttons[value].set_active(True)
        else:
            for b in buttons.values():
                b.set_active(False)
        pick.set_rgba(rgba(ACCENT_HEX.get(value, value if len(value) == 6 else "5e81ac")))
        busy.pop()

    def picked(b, _):
        if not busy:
            h = hex_of(b.get_rgba())
            if conf.set("ACCENT", h):
                win.set_accent(h)
    pick.connect("notify::rgba", picked)
    box.append(pick)
    row.add_suffix(box)
    conf.on_change("ACCENT", show)
    show(conf.get("ACCENT"))
    return row


IMAGE_EXT = (".jpg", ".jpeg", ".png", ".webp")
MAX_WALLPAPERS = 120


def path_list(conf, key):
    try:
        paths = json.loads(conf.get(key, "[]"))
    except ValueError:
        paths = []
    return [p for p in paths if isinstance(p, str)]


def wallpaper_dirs(conf):
    return path_list(conf, "WALLPAPER_DIRS")


def add_wallpapers(win, conf, paths):
    """Pictures chosen or dropped: remembered (WALLPAPER_PICTURES) unless a folder
    shows them already; a single one becomes the wallpaper. Dropped folders join
    the folders."""
    paths = [p for p in paths if p]                # None: not a local file
    folders = [p for p in paths if os.path.isdir(p)]
    pictures = [p for p in paths if p not in folders and p.lower().endswith(IMAGE_EXT)]
    if not folders and not pictures:
        win.toast("Only pictures on this computer (JPEG, PNG, WebP) and folders can be added")
        return False
    dirs = wallpaper_dirs(conf)
    new_dirs = [d for d in folders if d not in dirs]
    if new_dirs and not conf.set("WALLPAPER_DIRS", json.dumps(dirs + new_dirs), apply=False):
        return False
    known = path_list(conf, "WALLPAPER_PICTURES")
    shown = wallpapers(dirs + new_dirs)
    new = [p for p in dict.fromkeys(pictures) if p not in known and p not in shown]
    if new and not conf.set("WALLPAPER_PICTURES", json.dumps(new + known), apply=False):
        return False
    if len(paths) == 1 and pictures:
        return conf.set("WALLPAPER", pictures[0])
    win.toast("Added; click a picture to use it" if new or new_dirs else "Those are here already")
    return True


def wallpapers(dirs):
    """The pictures directly inside the chosen folders (not their subfolders)."""
    found = []
    for d in dirs:
        try:
            names = sorted(os.listdir(os.path.expanduser(d)), key=str.lower)
        except OSError:
            continue
        found += [os.path.join(os.path.expanduser(d), n) for n in names
                  if n.lower().endswith(IMAGE_EXT) and not n.startswith(".")]
    return list(dict.fromkeys(found))[:MAX_WALLPAPERS]


def tilde(path):
    home = os.path.expanduser("~")
    return "~" + path[len(home):] if path == home or path.startswith(home + "/") else path


def wallpaper_folders_row(win, conf):
    """The folders the picker shows pictures from: add (several at once), remove."""
    row = Adw.ExpanderRow(title="Folders")
    rows = []

    def save(dirs):
        conf.set("WALLPAPER_DIRS", json.dumps(dirs), apply=False)

    def fill(*_):
        for r in rows:
            row.remove(r)
        rows.clear()
        dirs = wallpaper_dirs(conf)
        row.set_subtitle(", ".join(os.path.basename(d.rstrip("/")) or d for d in dirs)
                         or "None: only the current wallpaper is shown")
        for d in dirs:
            r = Adw.ActionRow(title=os.path.basename(d.rstrip("/")) or d, subtitle=tilde(d))
            r.set_subtitle_lines(1)
            if not os.path.isdir(os.path.expanduser(d)):
                r.set_subtitle(tilde(d) + " — not found")
            r.add_suffix(button(icon="user-trash-symbolic", tooltip="Stop showing this folder",
                                on_click=lambda d=d: save([x for x in wallpaper_dirs(conf) if x != d])))
            row.add_row(r)
            rows.append(r)

    def add():
        dialog = Gtk.FileDialog(title="Choose wallpaper folders")
        pics = os.path.expanduser("~/Pictures")
        if os.path.isdir(pics):
            dialog.set_initial_folder(Gio.File.new_for_path(pics))

        def done(d, res):
            try:
                files = d.select_multiple_folders_finish(res)
            except GLib.Error:
                return
            dirs = wallpaper_dirs(conf)
            for k in range(files.get_n_items()):
                path = files.get_item(k).get_path()
                if path and path not in dirs:
                    dirs.append(path)
            save(dirs)
            row.set_expanded(True)
        dialog.select_multiple_folders(win, None, done)

    row.add_suffix(button("Add…", css=("flat",), tooltip="Add one or more folders", on_click=add))
    conf.on_change("WALLPAPER_DIRS", fill)
    fill()
    return row


def thumbnail(path, forget=None):
    """A picture to click; with forget, a button in its corner that calls it."""
    pic = Gtk.Picture.new_for_filename(path)
    pic.set_content_fit(Gtk.ContentFit.COVER)
    pic.set_size_request(150, 94)
    pic.set_tooltip_text(tilde(path))
    overlay = Gtk.Overlay(child=pic)
    if forget:
        remove = button(icon="window-close-symbolic", tooltip="Remove from this list (the file stays)",
                        css=("osd", "forget"), on_click=forget)
        remove.set_halign(Gtk.Align.END)
        remove.set_valign(Gtk.Align.START)
        overlay.add_overlay(remove)
    child = Gtk.FlowBoxChild(child=overlay)
    child.path = path
    return child


def wallpaper_chooser(win, conf):
    box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=8)
    flow = Gtk.FlowBox(selection_mode=Gtk.SelectionMode.SINGLE, max_children_per_line=4,
                       min_children_per_line=2, column_spacing=8, row_spacing=8, homogeneous=True)
    flow.add_css_class("wallpapers")
    empty = Gtk.Label(label="No pictures in these folders. Add a folder above, choose an image, or drop some here.",
                      wrap=True, xalign=0)
    empty.add_css_class("dim-label")
    more = Gtk.Label(xalign=0, wrap=True)
    more.add_css_class("dim-label")
    more.add_css_class("caption")

    def forget(path):
        conf.set("WALLPAPER_PICTURES", json.dumps([p for p in path_list(conf, "WALLPAPER_PICTURES") if p != path]),
                 apply=False)

    def fill(*_):
        flow.remove_all()
        current = conf.get("WALLPAPER")
        dirs = wallpaper_dirs(conf)
        found = wallpapers(dirs)
        # The ones added by hand first; one that is missing (a drive not plugged
        # in) is hidden, not forgotten
        added = [p for p in path_list(conf, "WALLPAPER_PICTURES") if os.path.exists(p)]
        paths = list(dict.fromkeys(added + found))
        if current and current not in paths and os.path.exists(current):
            paths.insert(0, current)
        for path in paths:
            child = thumbnail(path, (lambda p=path: forget(p)) if path in added else None)
            flow.append(child)
            if path == current:
                flow.select_child(child)
        empty.set_visible(not paths)
        more.set_visible(len(found) >= MAX_WALLPAPERS)
        more.set_label(f"Showing the first {MAX_WALLPAPERS} from the folders; choose a smaller folder to see the rest.")

    def select_current(path):
        child = flow.get_first_child()
        while child:
            if getattr(child, "path", None) == path:
                flow.select_child(child)
                return
            child = child.get_next_sibling()
        fill()

    flow.connect("child-activated", lambda f, c: conf.set("WALLPAPER", c.path))
    conf.on_change("WALLPAPER_DIRS", fill)
    conf.on_change("WALLPAPER_PICTURES", fill)
    conf.on_change("WALLPAPER", select_current)
    box.append(flow)
    box.append(empty)
    box.append(more)

    def choose():
        dialog = Gtk.FileDialog(title="Choose a wallpaper")
        filt = Gtk.FileFilter()
        filt.set_name("Images")
        for ext in IMAGE_EXT:
            filt.add_suffix(ext[1:])
        filters = Gio.ListStore.new(Gtk.FileFilter)
        filters.append(filt)
        dialog.set_filters(filters)

        def done(d, res):
            try:
                f = d.open_finish(res)
            except GLib.Error:
                return
            if f and f.get_path():
                add_wallpapers(win, conf, [f.get_path()])
        dialog.open(win, None, done)
    hint = Gtk.Label(label="Or drop pictures and folders anywhere on this page.", xalign=0, wrap=True)
    hint.add_css_class("dim-label")
    hint.add_css_class("caption")
    box.append(button("Choose an image…", css=(), on_click=choose))
    box.append(hint)
    box.set_margin_top(6)
    box.set_margin_bottom(6)
    fill()
    group_box = Adw.PreferencesRow(activatable=False)
    group_box.set_child(box)
    return group_box


# ---- Windows -----------------------------------------------------------------
# Floating windows' sizes: mbp-layout keeps each program's last (window-sizes.tsv);
# WINDOW_SIZES names the programs that open at a fixed one instead
SIZES_SEEN = os.path.join(os.environ.get("XDG_STATE_HOME", os.path.expanduser("~/.local/state")),
                          "mbp", "window-sizes.tsv")


def parse_sizes(text):
    """{program: (width, height)} from WINDOW_SIZES (program=WIDTHxHEIGHT,...)."""
    sizes = {}
    for item in (text or "").split(","):
        app, _, size = item.strip().partition("=")
        w, _, h = size.partition("x")
        if app and w.isdigit() and h.isdigit():
            sizes[app] = (int(w), int(h))
    return sizes


def seen_sizes():
    """{program: (width, height)}, the sizes mbp-layout remembered, latest first."""
    sizes = {}
    try:
        for line in open(SIZES_SEEN):
            f = line.rstrip("\n").split("\t")
            if len(f) == 3 and f[0] and f[1].isdigit() and f[2].isdigit():
                sizes.pop(f[0], None)
                sizes[f[0]] = (int(f[1]), int(f[2]))
    except OSError:
        pass
    return dict(reversed(sizes.items()))


def window_sizes(win, p, conf):
    """The programs with a fixed size, each opening a dialog to change it or
    take it off the list; + adds one."""
    g = group(p, "Window sizes", "A floating window opens at the size its program's last one had. "
              "The programs here open at a fixed size instead, however you resize them.",
              suffix=button(icon="list-add-symbolic", tooltip="Give a program a fixed size",
                            on_click=lambda: edit(None)))
    rows = []

    def fill():
        for r in rows:
            g.remove(r)
        rows.clear()
        fixed = parse_sizes(conf.get("WINDOW_SIZES"))
        for app, (w, h) in fixed.items():
            r = action_row(app, f"{w} × {h}", activatable=True)
            r.add_suffix(Gtk.Image(icon_name="go-next-symbolic"))
            r.connect("activated", lambda _r, app=app: edit(app))
            rows.append(r)
        if not fixed:
            rows.append(action_row("Every program opens at its last size"))
        for r in rows:
            g.add(r)

    def store(fixed):
        if conf.set("WINDOW_SIZES", ",".join(f"{a}={w}x{h}" for a, (w, h) in fixed.items()), apply=False):
            fill()

    def edit(app):
        fixed, seen = parse_sizes(conf.get("WINDOW_SIZES")), seen_sizes()
        dialog = Adw.Dialog(title="Fixed size" if app else "Give a program a fixed size", content_width=440)
        view = Adw.ToolbarView()
        header = Adw.HeaderBar(show_end_title_buttons=False, show_start_title_buttons=False)
        cancel = Gtk.Button(label="Cancel")
        save = Gtk.Button(label="Save", css_classes=["suggested-action"])
        header.pack_start(cancel)
        header.pack_end(save)
        view.add_top_bar(header)
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=12,
                      margin_top=12, margin_bottom=18, margin_start=18, margin_end=18)
        listbox = Gtk.ListBox(selection_mode=Gtk.SelectionMode.NONE, css_classes=["boxed-list"])
        # The program: one whose size was remembered (its app id), or typed in
        known = [a for a in seen if a not in fixed or a == app]
        pick = Adw.ComboRow(title="Program", enable_search=True)
        pick.set_model(Gtk.StringList.new(known + ["Other…"]))
        typed = Adw.EntryRow(title="Its app id, e.g. foot")
        width = Adw.SpinRow.new_with_range(100, 7680, 10)
        width.set_title("Width")
        height = Adw.SpinRow.new_with_range(100, 4320, 10)
        height.set_title("Height")
        if app and app not in known:
            pick.set_selected(len(known))
            typed.set_text(app)
        elif app:
            pick.set_selected(known.index(app))
        for r in (pick, typed, width, height):
            listbox.append(r)
        box.append(listbox)
        box.append(Gtk.Label(label="In pixels. A program's app id is what its windows are called to the "
                             "compositor: the list has those whose size was remembered.",
                             wrap=True, xalign=0, css_classes=["dim-label", "caption"]))
        if app:
            remove = Gtk.Button(label="Open at its last size again", css_classes=["destructive-action"],
                                halign=Gtk.Align.CENTER, margin_top=6)
            box.append(remove)

            def do_remove(*_):
                fixed.pop(app, None)
                store(fixed)
                dialog.close()
            remove.connect("clicked", do_remove)
        view.set_content(box)
        dialog.set_child(view)

        def chosen():
            i = pick.get_selected()
            return typed.get_text().strip() if i >= len(known) else known[i]

        def picked(*_):
            other = pick.get_selected() >= len(known)
            typed.set_visible(other)
            name = chosen()
            w, h = fixed.get(name) or seen.get(name) or (800, 600)    # as it is now
            width.set_value(w)
            height.set_value(h)
            update()

        def update(*_):
            name = chosen()
            save.set_sensitive(bool(name) and not any(c in name for c in "=, \t"))

        def do_save(*_):
            name = chosen()
            if app and app != name:
                fixed.pop(app, None)
            fixed[name] = (int(width.get_value()), int(height.get_value()))
            store(fixed)
            dialog.close()

        pick.connect("notify::selected", picked)
        typed.connect("changed", update)
        cancel.connect("clicked", lambda *_: dialog.close())
        save.connect("clicked", do_save)
        picked()
        if app:                                          # its own size, not the remembered one
            width.set_value(fixed[app][0])
            height.set_value(fixed[app][1])
        dialog.present(win)

    fill()


def windows(win, conf):
    p = page("Windows", "view-grid-symbolic")
    mango = compositor() == "mango"
    g = group(p, "Layout", "⌘ C goes to the workspace's next layout; ⌘ ⇧ C picks one from a menu: "
              "those chosen in the menu below.")
    choices = {"tabbed": "Tabbed", "tiled": "Tiled"} | ({"scrolling": "Scrolling"} if mango else {}) \
        | {"floating": "Floating"}
    g.add(combo_row(conf, "DEFAULT_LAYOUT", choices, "New workspaces open"))
    g.add(switch_row(conf, "FLOAT_FREE_SPACE"))

    # Which layouts the menu offers and the cycle goes through (LAYOUT_MENU);
    # one is always left on
    order = ["tiled", "scrolling", "tabbed", "grid", "deck", "centered", "right", "dwindle", "fair", "floating"]
    mango_only = {"scrolling", "grid", "deck", "centered", "right", "dwindle", "fair"}
    labels = {"right": "Right tiled"}
    shown = [m for m in order if m not in mango_only or mango]
    m = group(p, "In the menu", "The layouts ⌘ C goes through and ⌘ ⇧ C offers.")
    rows = {}

    default = "scrolling,floating"

    def chosen():
        picked = set((conf.get("LAYOUT_MENU") or default).split(","))
        if not mango and "scrolling" in picked:          # outside Mango it stands for tiled
            picked.add("tiled")
        return picked

    def changed(row, _):
        picked = chosen()
        for name, r in rows.items():
            (picked.add if r.get_active() else picked.discard)(name)
        if not mango:
            picked -= mango_only
        if not picked & set(shown):
            row.set_active(True)                     # not the last one
            return
        conf.set("LAYOUT_MENU", ",".join(x for x in order if x in picked), apply=False)

    on = chosen()
    for name in shown:
        r = Adw.SwitchRow(title=labels.get(name, name.capitalize()))
        r.set_active(name in on)
        rows[name] = r
        m.add(r)
    for r in rows.values():
        r.connect("notify::active", changed)

    window_sizes(win, p, conf)

    # How windows open and close, per layout (Mango: the only one with animations)
    if mango:
        a = group(p, "Animations", "How windows open and close on a workspace in each layout, with "
                  "Appearance → Animations on.")
        kinds = {"fade": "Fade", "zoom": "Zoom", "slide": "Slide", "collapse": "Collapse",
                 "none": "None"}
        for mode in shown:
            row = combo_row(conf, f"ANIM_{mode.upper()}", kinds, labels.get(mode, mode.capitalize()),
                            "Fade, grow and shrink at the middle, slide at the nearest edge, top and bottom borders "
                            "parting from the middle and meeting there, or none")
            row.set_sensitive(conf.get("ANIMATIONS") == "on")
            conf.on_change("ANIMATIONS", lambda value, row=row: row.set_sensitive(value == "on"))
            a.add(row)
    return p


# ---- Notifications -----------------------------------------------------------
def notifications(win, conf):
    p = page("Notifications", "preferences-system-notifications-symbolic")
    g = group(p, "Notifications")
    dnd = Adw.SwitchRow(title="Do not disturb", subtitle="Hide notifications until you turn this off")
    modes = run("makoctl", "mode").stdout.split()
    dnd.set_active("do-not-disturb" in modes)

    def toggle(r, _):
        r2 = run("makoctl", "mode", "-a" if r.get_active() else "-r", "do-not-disturb")
        if r2.returncode != 0:
            win.toast("Couldn't reach the notification daemon (mako)")
    dnd.connect("notify::active", toggle)
    g.add(dnd)
    g.add(spin_row(conf, "NOTIFY_TIMEOUT", "Hide after (seconds)", "0 keeps them until clicked"))
    g.add(combo_row(conf, "NOTIFY_POSITION", {
        "top-right": "Top right", "top-center": "Top centre", "top-left": "Top left",
        "bottom-right": "Bottom right", "bottom-center": "Bottom centre", "bottom-left": "Bottom left"},
        "Position"))
    row = action_row("Show the last notification again", activatable=True)
    row.connect("activated", lambda *_: run("makoctl", "restore"))
    g.add(row)
    test = action_row("Send a test notification", activatable=True)
    test.connect("activated", lambda *_: spawn("notify-send", "Desktop settings", "This is what notifications look like."))
    g.add(test)
    return p
