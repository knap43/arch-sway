"""The desktop's look for GTK 4 apps: flat, square corners, greys and the accent colour.

Plain Python with no GTK import, so mbp-conf can load it too: Settings applies
it to its own windows, and mbp-conf writes it to ~/.config/tether/style.css so
Tether looks the same.
"""

# name: (background, the text colour that reads on it); mbp-conf has the same.
ACCENTS = {"blue": ("#5e81ac", "#ffffff"), "teal": ("#88c0d0", "#1e1e1e"), "green": ("#a3be8c", "#1e1e1e"),
           "yellow": ("#ebcb8b", "#1e1e1e"), "orange": ("#d08770", "#1e1e1e"), "red": ("#bf616a", "#ffffff"),
           "purple": ("#b48ead", "#1e1e1e"), "grey": ("#6b6b6b", "#ffffff"),
           "everforest": ("#d3c6aa", "#2d353b"), "gruvbox": ("#cdbf9c", "#282828")}
# A theme's own accent in its light version; mbp-conf has the same
LIGHT_ACCENTS = {"gruvbox": ("#7c6f64", "#fbf1c7"), "everforest": ("#5c6a72", "#fdf6e3")}

# Each theme names libadwaita's colours plus the few of our own (mbp_*) that
# the rules below use, so the two themes differ only here.
DARK_COLOURS = """
@define-color window_bg_color #1e1e1e;
@define-color window_fg_color #dddddd;
@define-color view_bg_color #1e1e1e;
@define-color view_fg_color #dddddd;
@define-color headerbar_bg_color #2a2a2a;
@define-color headerbar_fg_color #dddddd;
@define-color sidebar_bg_color #232323;
@define-color card_bg_color #2a2a2a;
@define-color popover_bg_color #2a2a2a;
@define-color dialog_bg_color #2a2a2a;
@define-color mbp_sidebar #232323;
@define-color mbp_raised #2a2a2a;
@define-color mbp_hover #303030;
@define-color mbp_button #3b3b3b;
@define-color mbp_field #313131;
@define-color mbp_border #333333;
"""
LIGHT_COLOURS = """
@define-color window_bg_color #f2f2f2;
@define-color window_fg_color #1e1e1e;
@define-color view_bg_color #f2f2f2;
@define-color view_fg_color #1e1e1e;
@define-color headerbar_bg_color #e4e4e4;
@define-color headerbar_fg_color #1e1e1e;
@define-color sidebar_bg_color #e9e9e9;
@define-color card_bg_color #fbfbfb;
@define-color popover_bg_color #fbfbfb;
@define-color dialog_bg_color #fbfbfb;
@define-color mbp_sidebar #e9e9e9;
@define-color mbp_raised #fbfbfb;
@define-color mbp_hover #e6e6e6;
@define-color mbp_button #dcdcdc;
@define-color mbp_field #e4e4e4;
@define-color mbp_border #cfcfcf;
"""

BASE_CSS = """
* { border-radius: 0; }
/* Only the window paints the background: see-through (desktop_colours) without
   the layers inside it adding up */
window, window.background {
    background-color: @window_bg_color;
    /* Graph paper, like an engineering pad's: faint lines in the text colour
       every 16 px, stronger ones every fifth (as mbp-conf's graph_paper) */
    background-image: linear-gradient(to right, alpha(@window_fg_color, 0.10) 1px, transparent 1px),
                      linear-gradient(to bottom, alpha(@window_fg_color, 0.10) 1px, transparent 1px),
                      linear-gradient(to right, alpha(@window_fg_color, 0.05) 1px, transparent 1px),
                      linear-gradient(to bottom, alpha(@window_fg_color, 0.05) 1px, transparent 1px);
    background-size: 80px 80px, 80px 80px, 16px 16px, 16px 16px;
}
window .background, .view, preferencespage, scrolledwindow, toolbarview, navigation-view { background-color: transparent; }
headerbar { background-color: @mbp_raised; box-shadow: none; border-bottom: 1px solid @mbp_border; min-height: 38px; }
.navigation-sidebar, .sidebar-pane { background-color: @mbp_sidebar; }
.navigation-sidebar { padding: 6px 0; }
.navigation-sidebar row { padding: 8px 12px; margin: 0; }
.navigation-sidebar row:selected { background-color: @accent_bg_color; color: @accent_fg_color; }
.navigation-sidebar row:selected image { color: @accent_fg_color; }
.boxed-list, list.boxed-list, .card { background-color: @mbp_raised; box-shadow: none; border: 1px solid @mbp_border; }
row.activatable:hover { background-color: @mbp_hover; }
row separator, list.boxed-list > row { border-color: @mbp_border; }
button { box-shadow: none; }
button:not(.flat) { background-color: @mbp_button; }
/* Entries and bars cover the graph paper, as the cards do */
entry, spinbutton { background-color: @mbp_field; }
searchbar > revealer > box, actionbar > revealer > box, viewswitcherbar { background-color: @mbp_raised; }
button.suggested-action { background-color: @accent_bg_color; color: @accent_fg_color; }
/* The round things: switches are pills and slider handles circles, like GNOME's */
switch { border-radius: 9999px; }
switch slider { border-radius: 9999px; }
scale trough, scale highlight { border-radius: 0; }
scale slider { border-radius: 9999px; }
toast { border-radius: 0; background-color: @popover_bg_color; border: 1px solid @accent_bg_color; }
dialog-host > dialog, dialog .dialog-contents, window.dialog, alertdialog sheet, sheet { border-radius: 0; }
/* A dialog paints its own, solid surface: the rule above that clears
   ".background" inside the window would otherwise leave it see-through */
window dialog sheet, window dialog sheet.background, window dialog .dialog-contents { background-color: @dialog_bg_color; }
popover contents, popover > arrow { border-radius: 0; }
"""

# Tether's window has a few widgets Settings doesn't: content lists, entries,
# tabs and a view switcher. Square and flat to match.
TETHER_CSS = """
list.content { background-color: @mbp_raised; border: 1px solid @mbp_border; }
entry, spinbutton, dropdown > button, popover > contents { border: 1px solid @mbp_border; box-shadow: none; }
tabbar tab, viewswitcher button { border: 1px solid transparent; }
tabbar tab:selected, viewswitcher button:checked { border-color: @mbp_border; background-color: @mbp_raised; }
"""


def colours(theme, desktop=None):
    """The colours for the theme, light or dark: given the desktop's
    (background, text, opacity), those (the terminal's and the bar's, the
    theme's light version in light mode); else plain light or dark ones."""
    if desktop:
        return desktop_colours(*desktop)
    return LIGHT_COLOURS if theme == "light" else DARK_COLOURS


def desktop_colours(bg, fg, opacity):
    """libadwaita's colours from the desktop's background and text colours: the
    window as see-through as the terminal; what lies on it (headerbar, sidebar,
    cards, buttons, entries) the background mixed with a little of the text
    colour, as see-through as the window, so it covers the graph paper; a hover
    a faint tint over those; popovers and dialogs, their own surfaces, solid."""
    bg, fg = "#" + bg.lstrip("#"), "#" + fg.lstrip("#")
    try:
        op = max(0.0, min(1.0, float(opacity)))
    except (TypeError, ValueError):
        op = 1.0

    def mix(f):
        a, b = (tuple(int(c[i:i + 2], 16) for i in (1, 3, 5)) for c in (bg, fg))
        return "#" + "".join(f"{round(x + (y - x) * f):02x}" for x, y in zip(a, b))

    def tint(f):
        return f"alpha({fg}, {f})"

    def surface(f):
        return mix(f) if op >= 1 else f"alpha({mix(f)}, {op})"
    named = {
        "window_bg_color": f"alpha({bg}, {op})", "window_fg_color": fg,
        "view_bg_color": f"alpha({bg}, {op})", "view_fg_color": fg,
        "headerbar_bg_color": surface(0.05), "headerbar_fg_color": fg, "headerbar_backdrop_color": surface(0.03),
        "sidebar_bg_color": surface(0.03), "sidebar_fg_color": fg, "card_bg_color": surface(0.05), "card_fg_color": fg,
        "popover_bg_color": mix(0.08), "popover_fg_color": fg, "dialog_bg_color": mix(0.06), "dialog_fg_color": fg,
        "mbp_sidebar": surface(0.03), "mbp_raised": surface(0.05), "mbp_hover": tint(0.09),
        "mbp_button": surface(0.16), "mbp_field": surface(0.10), "mbp_border": tint(0.12),
    }
    # libadwaita 1.6+ draws with CSS variables (--window-bg-color, ...): the same
    variables = "".join(f"--{k.replace('_', '-')}: {v}; " for k, v in named.items() if not k.startswith("mbp_"))
    return "".join(f"@define-color {k} {v};\n" for k, v in named.items()) + f":root {{ {variables}}}\n"


def accent_pair(name, theme="dark"):
    """(colour, text on it) for an accent name, or a colour as rrggbb (picked in Settings)."""
    if theme == "light" and name in LIGHT_ACCENTS:
        return LIGHT_ACCENTS[name]
    if name in ACCENTS:
        return ACCENTS[name]
    h = (name or "").lstrip("#")
    if len(h) == 6 and all(c in "0123456789abcdefABCDEF" for c in h):
        r, g, b = (int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))
        lin = [c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in (r, g, b)]
        light = 0.2126 * lin[0] + 0.7152 * lin[1] + 0.0722 * lin[2] > 0.18
        return f"#{h.lower()}", "#1e1e1e" if light else "#ffffff"
    return ACCENTS["blue"]


def accent_css(name, theme="dark"):
    bg, fg = accent_pair(name, theme)
    return f"@define-color accent_bg_color {bg}; @define-color accent_fg_color {fg}; @define-color accent_color {bg};\n"


def tether_css(theme, accent, desktop=None):
    return colours(theme, desktop) + accent_css(accent, theme) + BASE_CSS + TETHER_CSS
