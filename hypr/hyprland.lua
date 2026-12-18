-- Hyprland Lua configuration (0.56+).
-- HDMI is on the left; DisplayPort is on the right.

local function desktop_state(key)
    local path = os.getenv("HOME") .. "/.config/hypr/desktop-state.conf"
    local file = io.open(path, "r")
    if not file then return nil end
    for line in file:lines() do
        local k, value = line:match("^([%w_-]+)=(.+)$")
        if k == key then file:close(); return value end
    end
    file:close()
    return nil
end

local function monitor_setting(output, field, fallback)
    local safe = output:gsub("[^%w_-]", "_")
    local value = desktop_state("monitor_" .. safe .. "_" .. field)
    if field == "scale" then
        local number = tonumber(value)
        return number and number >= 0.5 and number <= 3 and number or fallback
    end
    local number = tonumber(value)
    return number and math.floor(number) or fallback
end

local terminal = "alacritty"
local file_manager = "thunar"
local menu = "rofi -show drun"
local mod = "SUPER"
local screenshot = "mkdir -p \"${XDG_PICTURES_DIR:-$HOME/Pictures}\" && selection=\"$(slurp)\" && filename=\"${XDG_PICTURES_DIR:-$HOME/Pictures}/screenshot-$(date +%F-%H%M%S).png\" && grim -g \"$selection\" \"$filename\" && wl-copy < \"$filename\" && notify-send \"ScreenShot has been saved and copied to clipboard\" \"$filename\""

hl.monitor({
    output = "HDMI-A-2",
    mode = "1920x1080@75",
    position = string.format("%dx%d", monitor_setting("HDMI-A-2", "x", 0), monitor_setting("HDMI-A-2", "y", 0)),
    scale = monitor_setting("HDMI-A-2", "scale", 1),
})

hl.monitor({
    output = "DP-1",
    mode = "2560x1440@180",
    position = string.format("%dx%d", monitor_setting("DP-1", "x", 1920), monitor_setting("DP-1", "y", 0)),
    scale = monitor_setting("DP-1", "scale", 1),
})

hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")
hl.env("QT_QPA_PLATFORM", "wayland;xcb")
hl.env("QT_QPA_PLATFORMTHEME", "qt6ct")
-- Prefer dark palettes for GTK, libadwaita, and Qt applications.
hl.env("GTK_THEME", "Adwaita:dark")
hl.env("ADW_DEBUG_COLOR_SCHEME", "prefer-dark")
hl.env("QT_STYLE_OVERRIDE", "Fusion")
hl.env("MOZ_ENABLE_WAYLAND", "1")
hl.env("GTK_IM_MODULE", "fcitx")
hl.env("QT_IM_MODULE", "fcitx")
hl.env("XMODIFIERS", "@im=fcitx")
hl.env("INPUT_METHOD", "fcitx")
hl.env("XDG_CURRENT_DESKTOP", "Hyprland")
hl.env("XDG_SESSION_DESKTOP", "Hyprland")
hl.env("DESKTOP_SESSION", "Hyprland")

-- Frosted-glass waybar: blur whatever passes beneath the bar; ignore_alpha
-- keeps fully transparent pixels (the rounded corners) from blurring.
hl.layer_rule({
    match = { namespace = "waybar" },
    blur = true,
    ignore_alpha = 0.2,
})

hl.layer_rule({
    match = { namespace = "quickshell-bar" },
    blur = true,
    ignore_alpha = 0.2,
})

-- Same frosted-glass treatment for rofi (launcher + control panel).
hl.layer_rule({
    match = { namespace = "rofi" },
    blur = true,
    ignore_alpha = 0.2,
})

-- fcitx5 candidate window: frosted glass, same as the panel family.
hl.layer_rule({
    match = { namespace = "fcitx" },
    blur = true,
    ignore_alpha = 0.2,
})

-- Center new Swayimg windows on the monitor where they open.
hl.window_rule({
    name = "swayimg",
    match = { initial_class = "^swayimg$" },
    float = true,
    center = true,
})

-- Volume panel (waybar pulseaudio click / Super+C menu): floats as a
-- frosted popup, no compositor border — the GTK card draws its own hairline
-- and rounded corners. Blur needs no rule here: global decoration:blur
-- already applies to translucent windows.
-- NOTE: `move` rules with computed expressions ("100%-w-16 50") do not
-- apply in the Lua config (0.56); the panel positions itself via hyprctl
-- after mapping (see place_under_bar() in the scripts).
hl.window_rule({
    name  = "volpanel",
    match = { class = "^org.hyprland.volpanel$" },
    float = true,
    border_size = 0,
    rounding    = 14,
})

-- Network panel: same treatment; it self-positions one slot left of
-- volpanel so both can be open at once without overlapping.
hl.window_rule({
    name  = "netpanel",
    match = { class = "^org.hyprland.netpanel$" },
    float = true,
    border_size = 0,
    rounding    = 14,
})

-- Bluetooth panel: same treatment; third slot from the right.
hl.window_rule({
    name  = "btpanel",
    match = { class = "^org.hyprland.btpanel$" },
    float = true,
    border_size = 0,
    rounding    = 14,
})

-- Control center (Super+C): replaces the old rofi control menu; opens
-- centered on the focused monitor (self-positioned, see place_centered()).
-- Launching a detail panel from it closes it first (drill-down).
hl.window_rule({
    name  = "ccpanel",
    match = { class = "^org.hyprland.ccpanel$" },
    float = true,
    border_size = 0,
    rounding    = 14,
})

-- Media control panel (Super+N): transport + full song/video info for the
-- current player; the bar's mpris widget stays progress-only. Opens under
-- the bar, horizontally centered (below the mpris module).
hl.window_rule({
    name  = "mediapanel",
    match = { class = "^org.hyprland.mediapanel$" },
    float = true,
    border_size = 0,
    rounding    = 14,
})

-- Package viewer (Super+Y): everything pacman/yay installed — pacman -Qi
-- list with search, Explicit/AUR/Orphan filters, sizes and details.
hl.window_rule({
    name  = "pkgpanel",
    match = { class = "^org.hyprland.pkgpanel$" },
    float = true,
    border_size = 0,
    rounding    = 14,
})

-- Resource monitor (Super+R): live CPU cores, GPU, RAM/swap, disks,
-- network rates, temperatures and top processes.
hl.window_rule({
    name  = "syspanel",
    match = { class = "^org.hyprland.syspanel$" },
    float = true,
    border_size = 0,
    rounding    = 14,
})

hl.window_rule({
    name  = "traypanel",
    match = { class = "^org.hyprland.traypanel$" },
    float = true,
    border_size = 0,
    rounding    = 14,
})

hl.config({
    general = {
        -- The floating waybar is non-exclusive, so the top outer gap reserves
        -- its footprint (6px margin + 36px bar + breathing room) instead:
        -- maximized windows never slide under the bar.
        gaps_in = 5,
        gaps_out = { top = 46, right = 10, bottom = 10, left = 10 },
        border_size = 2, layout = "dwindle",
    },
    decoration = {
        rounding = 8,
        shadow = { enabled = true, range = 12, render_power = 3 },
        -- Acrylic / frosted-glass blur. Applies to translucent windows and to
        -- layer surfaces that carry a blur layer rule (see waybar below).
        blur = {
            enabled = true, size = 6, passes = 3,
            ignore_opacity = true, new_optimizations = true,
            noise = 0.03, contrast = 0.9, brightness = 1.0,
        },
    },
    animations = { enabled = true },
    dwindle = { preserve_split = true },
    -- "master" is available as an alternative layout (Super+T).
    master = { new_status = "master", mfact = 0.58 },
    -- Window groups are stacks: several windows share one tile and are
    -- switched via the groupbar tabs. Windows are stacked with Super+Alt+hjkl
    -- (see the binds below); Super+G alone only toggles the focused window's
    -- own membership, it never merges neighbors.
    group = {
        groupbar = {
            enabled = true, stacked = true, render_titles = true,
            disable_when_only = true,
        },
    },
    misc = { disable_hyprland_logo = true, disable_splash_rendering = true },
    input = {
        kb_layout = "us", follow_mouse = 1,
        touchpad = { natural_scroll = true },
    },
})

hl.on("hyprland.start", function()
    -- gsettings applies the preference to GTK/libadwaita apps that honor it.
    hl.exec_cmd("gsettings set org.gnome.desktop.interface color-scheme prefer-dark 2>/dev/null || true")
    hl.exec_cmd("gsettings set org.gnome.desktop.interface gtk-theme Adwaita-dark 2>/dev/null || true")
    -- Quickshell is now the active status bar; Waybar remains available as rollback.
    hl.exec_cmd("quickshell --path /home/ppqwqqq/.config/quickshell/hyprbar")
    -- Legacy XEmbed tray applications (for example WeChat/Clash Party) are
    -- bridged into the StatusNotifierItem tray consumed by Quickshell.
    hl.exec_cmd("pgrep -x xembedsniproxy >/dev/null || xembedsniproxy")
    -- SNI pixmap proxy: wraps pixmap-only tray items with IconName-based
    -- proxies so Quickshell can load their icons.
    -- NOTE: pgrep patterns are ^-anchored on purpose: exec runs via `sh -c`,
    -- whose own cmdline contains the plain pattern, so an unanchored pgrep
    -- always matches the launcher shell itself and skips the start.
    hl.exec_cmd("pgrep -f '^python3 .*sni-proxy\\.py' >/dev/null || nohup python3 /home/ppqwqqq/.config/hypr/sni-proxy.py < /dev/null > /tmp/sni-proxy.log 2>&1 &")
    -- No-op notification daemon: owns org.freedesktop.Notifications so apps
    -- can send without errors, displays nothing. Quickshell's media capsule
    -- shows the notifications via dbus-monitor (dunst is masked).
    hl.exec_cmd("pgrep -f '^python3 .*notif-blackhole\\.py' >/dev/null || nohup python3 /home/ppqwqqq/.config/hypr/notif-blackhole.py < /dev/null > /tmp/blackhole.log 2>&1 &")
    hl.exec_cmd("nm-applet --indicator")
    hl.exec_cmd("blueman-applet")
    hl.exec_cmd("tmux has-session -t main 2>/dev/null || tmux new-session -d -s main")
    hl.exec_cmd("/usr/lib/polkit-gnome/polkit-gnome-authentication-agent-1")
    hl.exec_cmd("swaybg -c 101010")
end)

hl.bind(mod .. " + Return", hl.dsp.exec_cmd(terminal))
hl.bind(mod .. " + slash", hl.dsp.exec_cmd("/home/ppqwqqq/.config/hypr/keybindpanel.py"))
hl.bind(mod .. " + D", hl.dsp.exec_cmd(menu))
hl.bind(mod .. " + E", hl.dsp.exec_cmd(file_manager))
hl.bind(mod .. " + SHIFT + S", hl.dsp.exec_cmd(screenshot))
hl.bind(mod .. " + Q", hl.dsp.window.close())
hl.bind(mod .. " + SHIFT + E", hl.dsp.exit())
hl.bind(mod .. " + F", hl.dsp.window.fullscreen())
hl.bind(mod .. " + V", hl.dsp.window.float({ action = "toggle" }))
hl.bind(mod .. " + M", hl.dsp.window.move({ workspace = "special:minimized" }))
hl.bind(mod .. " + SHIFT + M", hl.dsp.workspace.toggle_special("minimized"))
hl.bind(mod .. " + P", hl.dsp.window.pseudo())
-- z-order: move the focused window to top/bottom of the floating stack
hl.bind(mod .. " + Z", hl.dsp.window.alter_zorder({ mode = "top" }))
hl.bind(mod .. " + SHIFT + Z", hl.dsp.window.alter_zorder({ mode = "bottom" }))
hl.bind(mod .. " + Tab", hl.dsp.exec_cmd("rofi -show window"))
hl.bind(mod .. " + C", hl.dsp.exec_cmd("/home/ppqwqqq/.config/hypr/ccpanel.py"))
hl.bind(mod .. " + N", hl.dsp.exec_cmd("/home/ppqwqqq/.config/hypr/mediapanel.py"))
hl.bind(mod .. " + Y", hl.dsp.exec_cmd("/home/ppqwqqq/.config/hypr/pkgpanel.py"))
hl.bind(mod .. " + R", hl.dsp.exec_cmd("/home/ppqwqqq/.config/hypr/syspanel.py"))
hl.bind(mod .. " + B", hl.dsp.exec_cmd("/home/ppqwqqq/.config/hypr/traypanel.py"))

-- Window layouts and stacking. These are intentionally explicit so that you
-- can switch back to the familiar dwindle layout at any time.
-- NOTE: hl.dsp.layout() is the "layoutmsg" dispatcher (a message to the
-- current layout), not a layout switch. Switching layouts is done by setting
-- the general.layout config value, which applies live (REFRESH_LAYOUTS).
local function set_layout(name)
    return function() hl.config({ general = { layout = name } }) end
end

hl.bind(mod .. " + T", set_layout("master"))
hl.bind(mod .. " + SHIFT + T", set_layout("dwindle"))
hl.bind(mod .. " + G", hl.dsp.group.toggle())
hl.bind(mod .. " + bracketright", hl.dsp.group.next())
hl.bind(mod .. " + bracketleft", hl.dsp.group.prev())

-- Stacking: Super+Alt+hjkl stacks the focused window onto the neighbor in
-- that direction (the neighbor becomes a stack if it is not one already).
-- Super+Alt+O pulls the focused window back out of its stack; Super+G on a
-- stacked window dissolves the whole stack. Switch stack tabs with
-- Super+bracketleft / bracketright.
for key, direction in pairs({ h = "left", l = "right", k = "up", j = "down" }) do
    hl.bind(mod .. " + ALT + " .. key, hl.dsp.window.move({ into_or_create_group = direction }))
end
hl.bind(mod .. " + ALT + O", hl.dsp.window.move({ out_of_group = true }))

for key, direction in pairs({ h = "left", l = "right", k = "up", j = "down" }) do
    hl.bind(mod .. " + " .. key, hl.dsp.focus({ direction = direction }))
    hl.bind(mod .. " + SHIFT + " .. key, hl.dsp.window.move({ direction = direction }))
end

-- Super+arrow keys move the focused window. Floating windows are nudged by a
-- pixel step (40px per press, like keyboard dragging); tiled windows move
-- through the layout, same as Super+Shift+hjkl.
local arrow_step = 40
local arrow_deltas = {
    left  = { x = -arrow_step, y = 0 },
    right = { x = arrow_step,  y = 0 },
    up    = { x = 0, y = -arrow_step },
    down  = { x = 0, y = arrow_step },
}
for key, delta in pairs(arrow_deltas) do
    hl.bind(mod .. " + " .. key, function()
        local w = hl.get_active_window()
        if w and w.floating then
            hl.dispatch(hl.dsp.window.move({ x = delta.x, y = delta.y, relative = true }))
        else
            hl.dispatch(hl.dsp.window.move({ direction = key }))
        end
    end, { repeating = true })
end

-- Resize floating windows: Super+Ctrl+Arrow keys
local resize_step = 40
local resize_deltas = {
    left  = { x = -resize_step, y = 0 },
    right = { x = resize_step,  y = 0 },
    up    = { x = 0, y = -resize_step },
    down  = { x = 0, y = resize_step },
}
for key, delta in pairs(resize_deltas) do
    hl.bind(mod .. " + CTRL + " .. key, function()
        local w = hl.get_active_window()
        if w and w.floating then
            hl.dispatch(hl.dsp.window.resize({ x = delta.x, y = delta.y, relative = true }))
        end
    end, { repeating = true })
end

for i = 1, 6 do
    hl.bind(mod .. " + " .. i, hl.dsp.focus({ workspace = i }))
    hl.bind(mod .. " + SHIFT + " .. i, hl.dsp.window.move({ workspace = i }))
end

hl.bind(mod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mod .. " + mouse_up", hl.dsp.focus({ workspace = "e-1" }))
hl.bind(mod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true })
hl.bind(mod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- Media playback (playerctl)
hl.bind(mod .. " + comma",     hl.dsp.exec_cmd("playerctl previous"))
hl.bind(mod .. " + period",    hl.dsp.exec_cmd("playerctl play-pause"))
hl.bind(mod .. " + semicolon", hl.dsp.exec_cmd("playerctl next"))

-- Volume control (pactl)
hl.bind(mod .. " + equal",  hl.dsp.exec_cmd("pactl set-sink-volume @DEFAULT_SINK@ +5%"))
hl.bind(mod .. " + minus",  hl.dsp.exec_cmd("pactl set-sink-volume @DEFAULT_SINK@ -5%"))
hl.bind(mod .. " + 0",      hl.dsp.exec_cmd("pactl set-sink-mute @DEFAULT_SINK@ toggle"))

-- Only target screen backlights, never keyboard LEDs. Stay quiet on desktops
-- without a backlight and keep at least one hardware brightness step.
local function bind_brightness(key, shortcut, change)
    local command = "brightnessctl -q -c backlight --min-value=1 set " .. change .. " 2>/dev/null"
    hl.bind(key, hl.dsp.exec_cmd(command), { repeating = true })
    hl.bind(mod .. " + CTRL + " .. shortcut, hl.dsp.exec_cmd(command), { repeating = true })
end
bind_brightness("XF86MonBrightnessUp",   "equal", "+5%")
bind_brightness("XF86MonBrightnessDown", "minus", "5%-")

