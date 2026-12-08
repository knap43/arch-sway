-- Hyprland (0.57+, Lua config): the same keymap and conventions as the sway
-- flavour. Mod = Super: ⌘ on the MacBook; on a PC keyboard Alt and Win trade
-- places, so it is the Alt key there (see "Input").
-- Effects (blur, shadows, animations, rounding) are off: light on old GPUs.
-- Reference: https://wiki.hypr.land/configuring/ (checked against the wiki, Nov 2026)

local mod  = "SUPER"
local menu = "fuzzel"

-------------------------------------------------------------------------------
-- Monitor, look
-------------------------------------------------------------------------------

-- Desktop settings (mbp-settings), written for this machine by mbp-conf:
-- keyboard, touchpad, focus follows mouse, default layout and display scale.
local S = {}
do
    local ok, t = pcall(dofile, (os.getenv("HOME") or "") .. "/.config/mbp/generated/hyprland.lua")
    if ok and type(t) == "table" then S = t end
end
local function setting(key, default)
    if S[key] == nil then return default end
    return S[key]
end

hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1 })
for _, m in ipairs(setting("monitors", {})) do
    hl.monitor({ output = m.output, mode = "preferred", position = "auto", scale = m.scale })
end
-- Displays arranged in the Displays panel (mode, position, scale, rotation, off)
for _, m in ipairs(setting("displays", {})) do hl.monitor(m) end

hl.config({
    general = {
        gaps_in = setting("gaps_in", 0),
        gaps_out = setting("gaps_out", 0),
        border_size = setting("border_size", 2),
        col = {
            active_border = "rgb(" .. setting("accent", "5e81ac") .. ")",
            inactive_border = "rgb(" .. setting("accent_dim", "2a2a2a") .. ")",   -- the accent, dimmed
        },
        resize_on_border = false,
        layout = "dwindle",                  -- tiles inside, but windows open tabbed (see "Tabbed by default")
    },
    decoration = {
        rounding = setting("rounding", 0),
        -- When on (Settings → Appearance): as macOS, a large, very soft shadow
        -- centred under the window and pushed well down (deepest below, faint
        -- at the top), lighter for windows that aren't focused
        -- (render power 3: dark close to the window, then a long, faint tail)
        shadow = { enabled = setting("shadows", false), range = 36, render_power = 3,
                   offset = { 0, 16 }, color = "rgba(00000070)", color_inactive = "rgba(00000038)" },
        -- xray off: blur what's really behind a window, not only the wallpaper
        -- size and passes: Settings → Appearance → Blur strength
        -- popups: right-click menus and other pop-ups are blurred too
        blur = { enabled = setting("blur", false), xray = false, popups = true,
                 size = setting("blur_size", 10), passes = setting("blur_passes", 3) },
    },
    animations = { enabled = setting("animations", false) },
    -- New windows always open to the right (or below), not on the cursor's side
    dwindle = { preserve_split = true, force_split = 2 },
    group = {
        auto_group = true,                   -- new windows join the focused tab group
        group_on_movetoworkspace = true,     -- and so do windows sent to another workspace
        col = { border_active = "rgb(" .. setting("accent", "5e81ac") .. ")",
                border_inactive = "rgb(" .. setting("accent_dim", "2a2a2a") .. ")" },
        -- No group bar: a tabbed workspace's tabs are on Waybar, right of its
        -- layout (mbp-layout bar)
        groupbar = {
            enabled = false,
            font_size = 10,
            height = 18,
            col = { active = "rgb(" .. setting("accent", "5e81ac") .. ")", inactive = "rgb(2a2a2a)" },
            text_color = "rgb(" .. setting("accent_text", "ffffff") .. ")",
            text_color_inactive = "rgb(888888)",
        },
    },
    misc = {
        force_default_wallpaper = 0,
        disable_hyprland_logo = true,
        disable_splash_rendering = true,
        focus_on_activate = true,
        on_focus_under_fullscreen = 2,       -- switching to another window leaves fullscreen
    },
})

-------------------------------------------------------------------------------
-- Input
-------------------------------------------------------------------------------

hl.config({
    -- Hide the pointer after a few idle seconds and while typing (Settings → Mouse)
    cursor = {
        inactive_timeout = setting("hide_cursor_sec", 3),
        hide_on_key_press = setting("hide_cursor_typing", true),
    },
    input = {
        kb_layout = setting("kb_layout", "us,ru"),
        -- Alt+Shift switches layout (on a PC: the Win key, which sends Alt, as
        -- Alt and Win trade places there; on a Mac: Option); Caps Lock and
        -- Escape are swapped. mbp:swap_alt_win is defined in /etc/xkb.
        kb_options = setting("kb_options", "grp:alt_shift_toggle,caps:swapescape"),
        -- Binds follow the first layout (US), so they also work in Russian.
        resolve_binds_by_sym = false,
        repeat_delay = setting("repeat_delay", 300),
        repeat_rate = setting("repeat_rate", 35),
        follow_mouse = setting("follow_mouse", 1),   -- focus follows the pointer
        sensitivity = setting("sensitivity", 0),
        left_handed = setting("left_handed", false),
        touchpad = {
            tap_to_click = setting("tap_to_click", true),
            natural_scroll = setting("natural_scroll", true),
            disable_while_typing = setting("disable_while_typing", true),
            clickfinger_behavior = true,
        },
    },
})

-------------------------------------------------------------------------------
-- Autostart
-------------------------------------------------------------------------------

hl.on("hyprland.start", function()
    hl.exec_cmd("waybar")
    hl.exec_cmd("mbp-conf wallpaper")
    -- Notifications, tray icons, clipboard history, night light, popups, idle
    -- lock/suspend, Tether and (on the live USB) the walkthrough: shared by
    -- every compositor flavour, see /usr/local/bin/mbp-session-start.
    hl.exec_cmd("mbp-session-start")
end)

-------------------------------------------------------------------------------
-- Helpers
-------------------------------------------------------------------------------

-- Mod+S: the next workspace to the right; past the last one, a fresh empty
-- one (unless you're already on an empty one). move = take the window along.
local function workspace_next(move)
    local cur = hl.get_active_workspace()
    if not cur or not cur.id then return end
    local target
    for _, ws in ipairs(hl.get_workspaces()) do
        if not ws.special and ws.id and ws.id > cur.id
            and (not cur.monitor or not ws.monitor or ws.monitor.id == cur.monitor.id)
            and (not target or ws.id < target) then
            target = ws.id
        end
    end
    if not target then
        if (cur.windows or 0) == 0 then return end
        target = cur.id + 1
    end
    if move then
        hl.dispatch(hl.dsp.window.move({ workspace = target, follow = true }))
    else
        hl.dispatch(hl.dsp.focus({ workspace = target }))
    end
end

-- Mod+Shift+Tab: cycle through every window on every workspace (like Alt+Tab).
local function cycle_all(step)
    local wins = {}
    for _, w in ipairs(hl.get_windows()) do
        if w.mapped and not w.hidden and w.workspace and not w.workspace.special then
            wins[#wins + 1] = w
        end
    end
    if #wins == 0 then return end
    table.sort(wins, function(a, b)
        if a.workspace.id ~= b.workspace.id then return a.workspace.id < b.workspace.id end
        return a.stable_id < b.stable_id
    end)
    local idx = 0
    for i, w in ipairs(wins) do
        if w.active then idx = i end
    end
    local target = wins[((idx - 1 + step) % #wins) + 1]
    if idx == 0 then target = wins[1] end
    hl.dispatch(hl.dsp.focus({ window = target }))
end

-- Mod+Shift+Space: switch focus between floating and tiled windows.
local function focus_mode_toggle()
    local w = hl.get_active_window()
    if w and w.floating then
        hl.dispatch(hl.dsp.window.cycle_next({ tiled = true }))
    else
        hl.dispatch(hl.dsp.window.cycle_next({ floating = true }))
    end
end

-- Mod+[ / Mod+]: in a tab group (Mod+, or Mod+T) the previous / next tab, as
-- in sway; otherwise the previous / next window on this workspace.
local function tab_or_window(forward)
    local w = hl.get_active_window()
    if w and w.group and (w.group.size or 0) > 1 then
        hl.dispatch(forward and hl.dsp.group.next() or hl.dsp.group.prev())
    else
        hl.dispatch(hl.dsp.window.cycle_next({ next = forward }))
    end
end

-- With animations on (Settings → Appearance), they're for windows only: the
-- launcher, menus, bar and notifications (layers, popups) appear at once.
hl.animation({ leaf = "layers", enabled = false })
hl.animation({ leaf = "fadeLayers", enabled = false })
hl.animation({ leaf = "fadePopups", enabled = false })

-- Three-finger horizontal swipe on the touchpad switches workspaces
if setting("swipe", true) then
    hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })
end

-- ---- Tabbed by default -------------------------------------------------------
-- Like the sway flavour, new workspaces start tabbed. Hyprland's tabs are
-- window groups: the first tiled window on a workspace becomes a group, later
-- ones join the focused group (auto_group), and windows sent to a workspace
-- join its group (group_on_movetoworkspace). After Mod+. (tiled), new windows
-- tile alongside as usual; Mod+, makes the workspace tabbed again.
local function first_tiled_on_workspace(w)
    if not w or w.floating or w.group or not w.workspace or w.workspace.special then return false end
    for _, other in ipairs(hl.get_windows()) do
        if other.mapped and not other.floating and other.workspace
            and other.workspace.id == w.workspace.id and other.stable_id ~= w.stable_id then
            return false
        end
    end
    return true
end

-- Checked a moment later, once auto_group / group_on_movetoworkspace have had
-- their say, so a window is never wrapped in a group beside the one it joined.
local function tab_if_first(w)
    hl.timer(function()
        local cur = hl.get_window(w)
        if setting("tabbed", true) and first_tiled_on_workspace(cur) then hl.dispatch(hl.dsp.group.toggle({ window = cur })) end
    end, { timeout = 50, type = "oneshot" })
end
hl.on("window.open", tab_if_first)
hl.on("window.move_to_workspace", tab_if_first)   -- e.g. sent to an empty workspace

-- Mod+, / Mod+T: the whole workspace as tabs (sway's "layout tabbed").
local function tab_workspace()
    local w = hl.get_active_window()
    if not w or w.floating or not w.workspace then return end
    if not w.group then
        hl.dispatch(hl.dsp.group.toggle({ window = w }))
        w = hl.get_active_window()
        if not w or not w.group then return end
    end
    for _, other in ipairs(hl.get_windows()) do
        if other.mapped and not other.floating and not other.group and other.workspace
            and other.workspace.id == w.workspace.id and other.stable_id ~= w.stable_id then
            w.group:add(other)
        end
    end
end

-- Mod+.: tiled (sway's "layout toggle split"): break the tabs apart, or, when
-- the windows are already tiled, flip the split direction.
local function tile_or_flip()
    local w = hl.get_active_window()
    if w and w.group then
        hl.dispatch(hl.dsp.group.toggle({ window = w }))
    else
        hl.dispatch(hl.dsp.layout("togglesplit"))
    end
end

-- ---- Floating mode -----------------------------------------------------------
-- None of the three compositors has a floating layout, so this is one: picking
-- Floating from the Mod+Shift+C menu (or clicking the layout in the bar) floats every
-- window on the workspace, and windows opened on it, or moved to it, float too,
-- until another layout is picked, or Mod+, (tabbed) or Mod+. (tiled). Kept in $XDG_RUNTIME_DIR/mbp-floating
-- (workspace ids), so it lasts across reloads and mbp-layout can show it in
-- the bar. Tab groups are broken up first.
local FLOAT_FILE = (os.getenv("XDG_RUNTIME_DIR") or "/tmp") .. "/mbp-floating"
local floating_mode = {}
do
    local f = io.open(FLOAT_FILE, "r")
    if f then
        for line in f:lines() do
            if line ~= "" then floating_mode[line] = true end
        end
        f:close()
    end
end
local function save_floating_mode()
    local f = io.open(FLOAT_FILE, "w")
    if not f then return end
    for k in pairs(floating_mode) do f:write(k, "\n") end
    f:close()
end
local function ws_key(ws) return ws and ws.id and tostring(ws.id) or nil end
-- With new workspaces floating (Settings), those taken out of it are listed, as !id.
local function in_floating_mode(ws)
    local k = ws_key(ws)
    if k == nil or ws.special then return false end
    return floating_mode[k] == true or (setting("floating", false) and not floating_mode["!" .. k])
end
local function set_mark(k, on)
    floating_mode[k], floating_mode["!" .. k] = nil, nil
    local default = setting("floating", false)
    if on and not default then floating_mode[k] = true
    elseif not on and default then floating_mode["!" .. k] = true end
    save_floating_mode()
end
local function windows_on(ws)
    local out = {}
    for _, w in ipairs(hl.get_windows()) do
        if w.mapped and w.workspace and w.workspace.id == ws.id then out[#out + 1] = w end
    end
    return out
end

local function set_floating_mode(on)
    local ws = hl.get_active_workspace()
    local k = ws_key(ws)
    if not k or ws.special then return end
    set_mark(k, on)
    local wins = windows_on(ws)
    if on then
        for _, w in ipairs(wins) do
            local cur = hl.get_window(w)
            if cur and cur.group then hl.dispatch(hl.dsp.group.toggle({ window = cur })) end
        end
    end
    for _, w in ipairs(wins) do
        local cur = hl.get_window(w)
        if cur and (cur.floating and true or false) ~= on then
            hl.dispatch(hl.dsp.window.float({ action = on and "set" or "unset", window = cur }))
        end
    end
end

local function float_if_floating_mode(w)
    local cur = hl.get_window(w)
    if cur and not cur.floating and in_floating_mode(cur.workspace) then
        hl.dispatch(hl.dsp.window.float({ action = "set", window = cur }))
    end
end
hl.on("window.open", float_if_floating_mode)
hl.on("window.move_to_workspace", float_if_floating_mode)

-- A window that opens floating gets the size its program's last floating
-- window was given (each resize is kept at once): one size per program, in
-- $XDG_STATE_HOME/mbp/window-sizes.tsv (as mbp-layout does in sway and Mango):
-- program, width, height. Only a program's first window counts: one that opens
-- while its process has another window open (a dialog, or a second window)
-- keeps its own size and isn't remembered. A size is only taken from a window
-- that was floating at the previous look too, so a tiled size never passes for
-- a floating one.
local SIZES_FILE = (os.getenv("XDG_STATE_HOME") or (os.getenv("HOME") .. "/.local/state")) .. "/mbp/window-sizes.tsv"
local SIZES_KEPT = 500
local function wh(v)
    if type(v) ~= "table" then return nil end
    local w, h = v.x or v.w or v[1], v.y or v.h or v[2]
    if not w or not h then return nil end
    return math.floor(w + 0.5), math.floor(h + 0.5)
end
-- The remembered sizes, oldest first (a program's last line wins), and program -> its entry
local function load_sizes()
    local lines, newest = {}, {}
    local f = io.open(SIZES_FILE, "r")
    if f then
        for line in f:lines() do
            local app, w, h = line:match("^([^\t]+)\t(%d+)\t(%d+)$")
            if app then
                lines[#lines + 1] = { app = app, w = tonumber(w), h = tonumber(h) }
                newest[app] = #lines
            end
        end
        f:close()
    end
    local list, by_app = {}, {}
    for i, e in ipairs(lines) do
        if newest[e.app] == i then list[#list + 1] = e; by_app[e.app] = e end
    end
    return list, by_app
end
local function save_size(app, size)
    if not size or size[1] <= 0 or size[2] <= 0 then return end
    local old, by_app = load_sizes()
    local e = by_app[app]
    if e and e.w == size[1] and e.h == size[2] then return end
    local list = {}
    for _, o in ipairs(old) do
        if o.app ~= app then list[#list + 1] = o end
    end
    list[#list + 1] = { app = app, w = size[1], h = size[2] }
    os.execute("mkdir -p '" .. SIZES_FILE:match("^(.*)/[^/]*$"):gsub("'", "'\\''") .. "'")
    local f = io.open(SIZES_FILE .. ".tmp", "w")
    if not f then return end
    for i = math.max(1, #list - SIZES_KEPT + 1), #list do
        f:write(list[i].app, "\t", list[i].w, "\t", list[i].h, "\n")
    end
    f:close()
    os.rename(SIZES_FILE .. ".tmp", SIZES_FILE)
end
local firsts = {}          -- window address -> its program, for a process's only window
local was_floating = {}    -- window address -> floating at the last look
local last_size = {}       -- window address -> its last floating size
local saved = {}           -- window address -> the size last kept for it
local opened = {}          -- window address -> when it opened (os.time)
local function floating_size(cur)
    if not cur or not cur.floating or (cur.fullscreen or 0) ~= 0 then return nil end
    return wh(cur.size)
end
hl.on("window.open", function(w)
    -- after float_if_floating_mode, and whatever floated it, took effect
    hl.timer(function()
        local cur = hl.get_window(w)
        if not cur then return end
        local app = cur.class
        if not app or app == "" or app:find("[\t\n]") then return end
        for _, other in ipairs(hl.get_windows()) do
            if other.pid == cur.pid and other.address ~= cur.address then return end   -- a dialog, or a second window
        end
        firsts[cur.address] = app
        opened[cur.address] = os.time()
        local sw, sh = floating_size(cur)
        was_floating[cur.address] = sw ~= nil
        if not sw then return end
        local _, by_app = load_sizes()
        local want = by_app[app]
        if want and (want.w ~= sw or want.h ~= sh) then
            pcall(hl.dispatch, hl.dsp.window.resize({ x = want.w, y = want.h, window = cur }))
            pcall(hl.dispatch, hl.dsp.window.center({ window = cur }))
        end
    end, { timeout = 50, type = "oneshot" })
end)
-- Resizing by hand sends no event: look at the sizes whenever another event
-- comes, every second, and once more on closing; a new floating size is kept
-- at once (not in a window's first two seconds, while it's being sized).
local function note_size(cur)
    local address = cur.address
    local sw, sh = floating_size(cur)
    if sw and was_floating[address] then
        last_size[address] = { sw, sh }
        local s = saved[address]
        if (not s or s[1] ~= sw or s[2] ~= sh) and os.time() - (opened[address] or 0) >= 2 then
            saved[address] = { sw, sh }
            save_size(firsts[address], saved[address])
        end
    end
    was_floating[address] = sw ~= nil
end
local function note_sizes()
    for _, win in ipairs(hl.get_windows()) do
        if firsts[win.address] then note_size(win) end
    end
end
hl.on("window.active", note_sizes)
hl.on("window.update_state", note_sizes)
hl.timer(note_sizes, { timeout = 1000, type = "repeat" })
hl.on("window.close", function(w)
    if not w then return end
    local address = w.address
    local app = firsts[address]
    if not app then return end
    note_size(w)
    local size = last_size[address]
    firsts[address], was_floating[address], last_size[address] = nil, nil, nil
    saved[address], opened[address] = nil, nil
    save_size(app, size)
end)

-- The workspace's layout as the bar shows it: floating, tabbed (every tiled
-- window in one tab group) or tiled; an empty one: what new windows get.
local leaving_floating_or
local function workspace_mode(ws)
    if in_floating_mode(ws) then return "floating" end
    local tiled, all_grouped, size = 0, true, 0
    for _, w in ipairs(windows_on(ws)) do
        if not w.floating then
            tiled = tiled + 1
            if w.group then size = math.max(size, w.group.size or 0) else all_grouped = false end
        end
    end
    if tiled == 0 then return setting("tabbed", true) and "tabbed" or "tiled" end
    return (all_grouped and size == tiled) and "tabbed" or "tiled"
end

-- Leaving floating mode for the tabbed or tiled layout (Mod+, Mod+. or the menu).
-- leaving_floating(fn): leave it, then fn; leaving_floating_or(fn): in floating
-- mode only leave it (back to tiled), otherwise fn.
local function leaving_floating(fn)
    return function()
        if in_floating_mode(hl.get_active_workspace()) then
            set_floating_mode(false)
            if fn then hl.timer(fn, { timeout = 30, type = "oneshot" }) end
        else
            (fn or function() end)()
        end
    end
end
leaving_floating_or = function(fn)
    return function()
        if in_floating_mode(hl.get_active_workspace()) then set_floating_mode(false) else fn() end
    end
end

-- Mod+Return (tiled): the window takes the left half of the screen and the
-- rest share the right half. movetoroot makes it one side of the top split;
-- then it's turned side by side, put on the left and set to 50/50.
local function xy(v)
    if type(v) ~= "table" then return nil end
    return v.x or v[1], v.y or v[2]
end
local function to_left_half()
    local w = hl.get_active_window()
    if not w or w.floating then return end
    hl.dispatch(hl.dsp.layout("movetoroot"))
    local function step(fn) hl.timer(fn, { timeout = 30, type = "oneshot" }) end
    step(function()
        local cur = hl.get_window(w)
        local mon = cur and cur.monitor
        if not cur or not mon then return end
        local mw = mon.width / (mon.scale or 1)
        local sw = xy(cur.size)
        if sw and sw > mw * 0.75 then                  -- top/bottom split: make it side by side
            hl.dispatch(hl.dsp.layout("togglesplit"))
        end
        step(function()
            cur = hl.get_window(w)
            local x = cur and xy(cur.at)
            local mx = mon.x or (mon.position and mon.position.x) or 0
            if x and x > mx + mw / 4 then              -- it ended up on the right
                hl.dispatch(hl.dsp.layout("swapsplit"))
            end
            hl.dispatch(hl.dsp.layout("splitratio 1 exact"))
        end)
    end)
end

-- Switch the workspace between tabbed and tiled (layout_toggle: no key by default).
local function tabs_or_tiles()
    local w = hl.get_active_window()
    if w and w.group then
        hl.dispatch(hl.dsp.group.toggle({ window = w }))
    else
        tab_workspace()
    end
end

-- mbp-layout (the bar's layout button: tiled → tabbed → floating) runs
-- `hyprctl eval 'mbp_layout("cycle")'`; also "tiled", "tabbed", "floating", "float".
-- Clicking a tab on the bar: `hyprctl eval 'mbp_focus("0x...")'` (mbp-layout
-- tab-focus) shows that window, its tab in the group.
function mbp_focus(address)
    for _, w in ipairs(hl.get_windows()) do
        if w.address == address then
            hl.dispatch(hl.dsp.focus({ window = w }))
            return
        end
    end
end

function mbp_layout(cmd)
    local ws = hl.get_active_workspace()
    if not ws or not ws.id or ws.special then return end
    local mode = workspace_mode(ws)
    if #windows_on(ws) == 0 then
        -- nothing to arrange: only floating mode can be switched on or off
        if cmd == "cycle" or cmd == "float" then cmd = mode == "floating" and "tiled" or "floating" end
        if (cmd == "floating") ~= (mode == "floating") then
            set_mark(ws_key(ws), cmd == "floating")
        end
        return
    end
    if cmd == "cycle" then cmd = ({ tiled = "tabbed", tabbed = "floating", floating = "tiled" })[mode] end
    if cmd == "float" then cmd = mode == "floating" and "tiled" or "floating" end
    if cmd == mode then return end
    if cmd == "floating" then
        set_floating_mode(true)
    elseif cmd == "tabbed" then
        leaving_floating(tab_workspace)()
    elseif cmd == "tiled" then
        if mode == "floating" then
            set_floating_mode(false)
        else
            local w = hl.get_active_window()
            if w and w.group then hl.dispatch(hl.dsp.group.toggle({ window = w })) end
        end
    end
end

local function bind(keys, action, opts) hl.bind(mod .. " + " .. keys, action, opts) end
local function run(cmd) return hl.dsp.exec_cmd(cmd) end

-------------------------------------------------------------------------------
-- Windows (apps, closing, fullscreen, floating and the like are further down,
-- under "Shortcuts you can change in Settings")
-------------------------------------------------------------------------------

bind("bracketleft",  function() tab_or_window(false) end)
bind("bracketright", function() tab_or_window(true) end)
bind("SHIFT + space", focus_mode_toggle)

-- Mod+H J K L resize (narrower, taller, shorter, wider; hold to repeat), Mod+arrows
-- focus, and Shift with either moves the window
for key, dir in pairs({ H = "l", J = "d", K = "u", L = "r",
                        left = "l", down = "d", up = "u", right = "r" }) do
    if #key > 1 then bind(key, hl.dsp.focus({ direction = dir })) end
    bind("SHIFT + " .. key, hl.dsp.window.move({ direction = dir }))
end
for key, d in pairs({ H = { -20, 0 }, J = { 0, 20 }, K = { 0, -20 }, L = { 20, 0 } }) do
    bind(key, hl.dsp.window.resize({ x = d[1], y = d[2], relative = true }), { repeating = true })
end

-- Drag with Mod + left button, resize with Mod + right button
bind("mouse:272", hl.dsp.window.drag(),   { mouse = true })
bind("mouse:273", hl.dsp.window.resize(), { mouse = true })

-------------------------------------------------------------------------------
-- Workspaces
-------------------------------------------------------------------------------

-- Mod+A / Mod+S: previous / next. Past the last one, Mod+S opens a fresh one.
bind("A",         hl.dsp.focus({ workspace = "m-1" }))
bind("S",         function() workspace_next(false) end)
bind("SHIFT + A", hl.dsp.window.move({ workspace = "m-1", follow = true }))
bind("SHIFT + S", function() workspace_next(true) end)

for i = 1, 10 do
    local key = tostring(i % 10)             -- workspace 10 is on the 0 key
    -- ⌘0 itself mutes (a Media shortcut): workspace 10 is reached with ⌘A / ⌘S
    if i < 10 then bind(key, hl.dsp.focus({ workspace = i })) end
    bind("SHIFT + " .. key, hl.dsp.window.move({ workspace = i, follow = false }))
end

-------------------------------------------------------------------------------
-- Layout
-------------------------------------------------------------------------------

bind("backslash", hl.dsp.layout("preselect r"))   -- next window opens to the right
bind("period",    leaving_floating_or(tile_or_flip)) -- tiled (again: flip the split)
bind("comma",     leaving_floating(tab_workspace)) -- tabbed

hl.define_submap("resize", function()
    local step = 20
    for key, d in pairs({ H = { -step, 0 }, left = { -step, 0 }, L = { step, 0 }, right = { step, 0 },
                          K = { 0, -step }, up = { 0, -step }, J = { 0, step }, down = { 0, step } }) do
        hl.bind(key, hl.dsp.window.resize({ x = d[1], y = d[2], relative = true }), { repeating = true })
    end
    hl.bind("Return", hl.dsp.submap("reset"))
    hl.bind("Escape", hl.dsp.submap("reset"))
end)

-------------------------------------------------------------------------------
-- Shortcuts you can change in Settings
-------------------------------------------------------------------------------
-- Settings → Keyboard shortcuts keeps which keys do what (defaults and your
-- own) in the generated hyprland.lua; this table says what each action does.

local ACTIONS = {
    terminal        = run("mbp-terminal"),     -- in Thunar's folder, when it's focused
    launcher        = run(menu),
    files           = run("thunar"),
    browser         = run("flatpak run app.zen_browser.zen"),
    clipboard       = run('cliphist list | fuzzel --dmenu --prompt "Clipboard: " | cliphist decode | wl-copy'),
    settings        = run("mbp-settings"),
    close           = hl.dsp.window.close(),
    next_window     = function() tab_or_window(true) end, -- the next window here (or tab)
    prev_tab        = function() tab_or_window(false) end, -- as Mod+[ and Mod+]
    next_tab        = function() tab_or_window(true) end,
    layout_menu     = run("mbp-layout menu"),            -- pick tiled, tabbed or floating
    layout_cycle    = function() mbp_layout("cycle") end, -- tiled → tabbed → floating
    other_monitor   = run("mbp-layout monitor"),
    to_other_monitor = run("mbp-layout monitor move"),
    layout_floating = function() mbp_layout("floating") end,
    layout_tabbed   = function() mbp_layout("tabbed") end,
    layout_tiled    = function() mbp_layout("tiled") end,
    layout_toggle   = leaving_floating_or(tabs_or_tiles), -- tabbed <-> tiled (floating: tiled)
    fullscreen      = hl.dsp.window.fullscreen(),
    float           = hl.dsp.window.float({ action = "toggle" }),
    float_all       = function() mbp_layout("float") end, -- floating mode for this workspace
    left_half       = to_left_half,                      -- tiled: this window takes the left half
    cycle_windows   = function() cycle_all(1) end,       -- every window, everywhere
    scratchpad_move = hl.dsp.window.move({ workspace = "special:scratch", follow = false }),
    scratchpad_show = hl.dsp.workspace.toggle_special("scratch"),
    resize_mode     = hl.dsp.submap("resize"),
    play_pause      = run("playerctl play-pause"),
    previous        = run("playerctl previous"),
    next            = run("playerctl next"),
    volume_up       = run("mbp-osd volume up"),
    volume_down     = run("mbp-osd volume down"),
    mute            = run("mbp-osd volume mute"),
    cheatsheet      = run("mbp-shortcuts --toggle"),
    screenshot      = run("mbp-screenshot"),
    screenshot_full = run("mbp-screenshot --full"),
    power_menu      = run("mbp-power-menu"),
    lock            = run("mbp-lock"),
    theme           = run("mbp-theme"),
    nightlight      = run("mbp-nightlight toggle"),
    reload          = hl.dsp.reload_config(),
}

local function combo(s)
    local keys = s.key
    if s.mods ~= "" then keys = s.mods .. " + " .. keys end
    if s.mod then keys = mod .. " + " .. keys end
    return keys
end
-- The defaults, should the generated file be missing (Settings writes the real list).
local DEFAULT_SHORTCUTS = {
    { mod = true, mods = "", key = "D", action = "terminal" },
    { mod = true, mods = "", key = "space", action = "launcher" },
    { mod = true, mods = "", key = "Q", action = "launcher" },
    { mod = true, mods = "", key = "E", action = "files" },
    { mod = true, mods = "", key = "B", action = "browser" },
    { mod = true, mods = "", key = "V", action = "clipboard" },
    { mod = true, mods = "", key = "W", action = "close" },
    { mod = true, mods = "", key = "Tab", action = "next_window" },
    { mod = true, mods = "", key = "Z", action = "prev_tab" },
    { mod = true, mods = "", key = "X", action = "next_tab" },
    { mod = true, mods = "SHIFT", key = "C", action = "layout_menu" },
    { mod = true, mods = "", key = "C", action = "layout_cycle" },
    { mod = true, mods = "", key = "O", action = "other_monitor" },
    { mod = true, mods = "SHIFT", key = "O", action = "to_other_monitor" },
    { mod = true, mods = "", key = "F", action = "fullscreen" },
    { mod = true, mods = "SHIFT", key = "F", action = "float" },
    { mod = true, mods = "", key = "Return", action = "left_half" },
    { mod = true, mods = "SHIFT", key = "Tab", action = "cycle_windows" },
    { mod = true, mods = "SHIFT", key = "grave", action = "scratchpad_move" },
    { mod = true, mods = "", key = "grave", action = "scratchpad_show" },
    { mod = true, mods = "", key = "R", action = "resize_mode" },
    { mod = true, mods = "", key = "P", action = "play_pause" },
    { mod = true, mods = "", key = "semicolon", action = "previous" },
    { mod = true, mods = "", key = "apostrophe", action = "next" },
    { mod = true, mods = "", key = "equal", action = "volume_up" },
    { mod = true, mods = "", key = "minus", action = "volume_down" },
    { mod = true, mods = "", key = "0", action = "mute" },
    { mod = true, mods = "", key = "slash", action = "cheatsheet" },
    { mod = true, mods = "CTRL", key = "S", action = "screenshot" },
    { mod = true, mods = "CTRL + SHIFT", key = "S", action = "screenshot_full" },
    { mod = true, mods = "", key = "Escape", action = "power_menu" },
    { mod = true, mods = "SHIFT", key = "Q", action = "power_menu" },
    { mod = true, mods = "", key = "T", action = "theme" },
    { mod = true, mods = "", key = "N", action = "nightlight" },
    { mod = true, mods = "SHIFT", key = "R", action = "reload" },
}
for _, s in ipairs(setting("shortcuts", DEFAULT_SHORTCUTS)) do
    if ACTIONS[s.action] then hl.bind(combo(s), ACTIONS[s.action]) end
end
for _, s in ipairs(setting("custom_shortcuts", {})) do
    hl.bind(combo(s), run(s.command))
end

-- Settings switches to this submap while you press a new shortcut, so the keys
-- reach it; Mod+Ctrl+Escape leaves it should Settings go away.
hl.define_submap("mbp-capture", function()
    hl.bind(mod .. " + CTRL + Escape", hl.dsp.submap("reset"))
end)

-- Laptop function keys (work on the lock screen too); levels pop up via wob
local locked = { locked = true, repeating = true }
hl.bind("XF86MonBrightnessUp",   run("mbp-osd brightness up"),   locked)
hl.bind("XF86MonBrightnessDown", run("mbp-osd brightness down"), locked)
hl.bind("XF86KbdBrightnessUp",   run("mbp-osd keyboard up"),     locked)
hl.bind("XF86KbdBrightnessDown", run("mbp-osd keyboard down"),   locked)
hl.bind("XF86AudioRaiseVolume",  run("mbp-osd volume up"),       locked)
hl.bind("XF86AudioLowerVolume",  run("mbp-osd volume down"),     locked)
hl.bind("XF86AudioMute",         run("mbp-osd volume mute"),     { locked = true })
hl.bind("XF86AudioPlay",         run("playerctl play-pause"),    { locked = true })
hl.bind("XF86AudioNext",         run("playerctl next"),          { locked = true })
hl.bind("XF86AudioPrev",         run("playerctl previous"),      { locked = true })

-------------------------------------------------------------------------------
-- Window rules
-------------------------------------------------------------------------------

hl.window_rule({ name = "float-pavucontrol", match = { class = "^(org.pulseaudio.pavucontrol|pavucontrol)$" },
                 float = true })
hl.window_rule({ name = "float-nm-editor", match = { class = "^nm-connection-editor$" }, float = true })
hl.window_rule({ name = "live-welcome", match = { class = "^live-welcome$" },
                 float = true, size = "780 560", center = true })
hl.window_rule({ name = "mbp-shortcuts", match = { class = "^mbp-shortcuts$" },
                 float = true, size = "820 640", center = true })
hl.window_rule({ name = "suppress-maximize", match = { class = ".*" }, suppress_event = "maximize" })
-- With blur on (Settings → Appearance), menus (fuzzel: "launcher") and the bar
-- blur what's behind them too: layers aren't blurred unless a rule says so.
-- blur_popups: the bar's tooltips and tray menus as well.
if setting("blur", false) then
    hl.layer_rule({ name = "blur-menus", match = { namespace = "^launcher$" }, blur = true,
                    blur_popups = true })
    -- the bar's see-through parts (the room around its islands, and their
    -- shadow) aren't blurred: ignore_alpha
    hl.layer_rule({ name = "blur-bar", match = { namespace = "^waybar$" }, blur = true,
                    blur_popups = true, ignore_alpha = 0.5 })
end


