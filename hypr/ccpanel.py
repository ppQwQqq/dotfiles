#!/usr/bin/env python3
"""GTK4/libadwaita frosted control center for Super+C."""
import json
import os
import re
import subprocess
import tempfile

from gtk4_panel import (
    Adw, Gio, GLib, Gtk, Pango, add_escape_handler, hyprctl,
    install_css, place_window, setup_prgname, use_step_increment_for_mouse_wheel,
)

setup_prgname("ccpanel")

POLL = 1.0
MAX_VOL = 150
HOT_VOL = 100
FONT = '"FiraCode Nerd Font Propo", "Noto Sans CJK SC", sans-serif'
STATE_PATH = os.path.expanduser("~/.config/hypr/desktop-state.conf")
SHORTCUT_PANEL = os.path.expanduser("~/.config/hypr/keybindpanel.py")
DETAIL_PANELS = [
    ("󰛳  Network", os.path.expanduser("~/.config/hypr/netpanel.py")),
    ("󰕾  Sound", os.path.expanduser("~/.config/hypr/volpanel.py")),
    ("󰂯  Bluetooth", os.path.expanduser("~/.config/hypr/btpanel.py")),
    ("󰐊  Media", os.path.expanduser("~/.config/hypr/mediapanel.py")),
]
BAR_COMPONENTS = [
    ("bar_workspace", "󰨊  Workspaces"),
    ("bar_clock", "󰥔  Clock"),
    ("bar_net", "󰓅  Transfer"),
    ("bar_cpu", "󰍛  CPU"),
    ("bar_fcitx", "󰌌  Input method"),
    ("bar_network", "󰤨  Network"),
    ("bar_bluetooth", "󰂯  Bluetooth"),
    ("bar_volume", "󰕾  Volume"),
    ("bar_battery", "󰁹  Battery"),
    ("bar_tray", "󰀻  Tray"),
]
DEFAULT_STATE = {"theme": "dark", **{key: "1" for key, _ in BAR_COMPONENTS}}

CSS = f"""
* {{ font-family: {FONT}; font-size: 13px; outline-width: 0; }}
window, viewport, scrolledwindow {{ background: transparent; }}
.card {{ background: rgba(22,24,33,.94); border: 1px solid rgba(255,255,255,.10); border-radius: 14px; color: #dfe2ee; transition: border-color 200ms ease, box-shadow 200ms ease; }}
.card.focused {{ border-color: rgba(122,162,247,.50); box-shadow: 0 0 12px 2px rgba(122,162,247,.18); }}
.card.light {{ background: rgba(246,247,251,.96); border-color: rgba(20,25,40,.16); color: #202432; }}
.card.light.focused {{ border-color: rgba(122,162,247,.50); box-shadow: 0 0 12px 2px rgba(122,162,247,.15); }}
.hdr {{ padding: 12px 10px 6px 16px; }}
.title {{ font-size: 15px; font-weight: 700; color: #c0caf5; }}
.light .title {{ color: #30394f; }}
.focus-indicator {{ font-size: 9px; color: #7aa2f7; padding: 0 4px; opacity: 0; transition: opacity 200ms ease; }}
.focused .focus-indicator {{ opacity: 1; }}
.gear {{ background: transparent; border: none; border-radius: 8px; color: #9aa1b5; padding: 2px 6px; font-size: 15px; }}
.gear:hover, .tile:hover, .launch:hover, .act:hover, .mute:hover, .setting:hover {{ background: rgba(255,255,255,.10); color: #dfe2ee; }}
separator {{ background: rgba(255,255,255,.07); min-height: 1px; }}
.stack-switcher {{ padding: 7px 10px 5px; background: transparent; }} .stack-switcher button {{ min-height: 28px; padding: 3px 10px; border-radius: 8px; color: #9aa1b5; }} .stack-switcher button:checked {{ background: rgba(122,162,247,.20); color: #c0caf5; }}
.section {{ color: #9aa1b5; font-size: 11px; font-weight: 700; padding: 10px 16px 4px; }}
.tiles {{ padding: 2px 12px 6px; }}
.tile {{ background: rgba(255,255,255,.05); border: 1px solid rgba(255,255,255,.08); border-radius: 12px; padding: 10px 4px 8px; color: #dfe2ee; }}
.tile:checked {{ background: rgba(122,162,247,.20); border-color: rgba(122,162,247,.45); }}
.tile-icon {{ font-size: 17px; color: #9aa1b5; }} .tile:checked .tile-icon {{ color: #7aa2f7; }}
.tile-name {{ font-weight: 700; font-size: 12px; color: #c0caf5; }} .tile-sub {{ font-size: 11px; color: #9aa1b5; }}
.vrow {{ padding: 2px 10px 4px 16px; }} .vrow .pct {{ color: #9aa1b5; min-width: 42px; padding: 0 2px; }} .pct.hot {{ color: #e0af68; }} .vrow.muted .name {{ color: #9aa1b5; }}
.mute {{ background: transparent; border: none; border-radius: 8px; color: #b7bdd1; padding: 2px 5px; font-size: 14px; }} .mute:checked {{ color: #f7768e; }}
scale {{ padding: 6px 0; background: transparent; }} scale trough {{ min-height: 6px; border-radius: 3px; background: rgba(255,255,255,.10); }} scale highlight {{ border-radius: 3px; background: #7aa2f7; }} scale.hot highlight {{ background: #e0af68; }} scale slider {{ min-width: 14px; min-height: 14px; margin: -5px -1px; border-radius: 7px; background: #c0caf5; border: 2px solid #161821; }}
.launch-row {{ padding: 2px 12px 8px; }} .launch {{ background: rgba(255,255,255,.05); border: 1px solid rgba(255,255,255,.08); border-radius: 10px; padding: 9px 6px; color: #dfe2ee; font-weight: 600; font-size: 12px; }}
.setting-row {{ padding: 3px 14px; }} .setting {{ background: rgba(255,255,255,.045); border: 1px solid rgba(255,255,255,.07); border-radius: 9px; padding: 7px 10px; color: #dfe2ee; }}
.monitor-row {{ padding: 3px 14px; }} .monitor-name {{ color: #c0caf5; font-weight: 700; min-width: 105px; }} .hint {{ color: #9aa1b5; font-size: 11px; }} .status {{ color: #9ece6a; font-size: 11px; padding: 3px 16px 8px; }} .status.error {{ color: #f7768e; }}
.act-row {{ padding: 2px 12px 12px; }} .act {{ background: rgba(255,255,255,.05); border: 1px solid rgba(255,255,255,.08); border-radius: 10px; padding: 9px 2px 7px; color: #b7bdd1; }} .act-icon {{ font-size: 15px; }} .act-label {{ font-size: 11px; }} .act.armed {{ background: rgba(247,118,142,.22); color: #f7768e; }}
"""


def sh(*cmd):
    try:
        return subprocess.run(cmd, capture_output=True, text=True, timeout=3).stdout.strip()
    except Exception:
        return ""


def read_state():
    state = dict(DEFAULT_STATE)
    try:
        with open(STATE_PATH, encoding="utf-8") as stream:
            for raw in stream:
                key, sep, value = raw.strip().partition("=")
                if not sep or not key:
                    continue
                if key in state:
                    state[key] = value if key == "theme" else ("1" if value == "1" else "0")
                elif key.startswith("monitor_") and re.fullmatch(r"monitor_[A-Za-z0-9_-]+_(scale|x|y)", key):
                    state[key] = value
    except OSError:
        pass
    return state


def write_state(state):
    os.makedirs(os.path.dirname(STATE_PATH), exist_ok=True)
    fd, temp = tempfile.mkstemp(prefix="desktop-state.", dir=os.path.dirname(STATE_PATH), text=True)
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as stream:
            for key in DEFAULT_STATE:
                value = state.get(key, DEFAULT_STATE[key])
                stream.write(f"{key}={value}\n")
            for key in sorted(state):
                if key.startswith("monitor_") and re.fullmatch(r"monitor_[A-Za-z0-9_-]+_(scale|x|y)", key):
                    stream.write(f"{key}={state[key]}\n")
        os.chmod(temp, 0o600)
        os.replace(temp, STATE_PATH)
    finally:
        try:
            os.unlink(temp)
        except FileNotFoundError:
            pass


def wifi_on(): return sh("nmcli", "radio", "wifi") == "enabled"
def bt_on(): return any(line.strip() == "Powered: yes" for line in sh("bluetoothctl", "show").splitlines())
def sink_volume():
    match = re.search(r"(\d+)%", sh("pactl", "get-sink-volume", "@DEFAULT_SINK@"))
    return int(match.group(1)) if match else 0
def sink_muted(): return sh("pactl", "get-sink-mute", "@DEFAULT_SINK@").endswith("yes")
def wifi_ssid():
    for line in sh("nmcli", "-t", "-f", "ACTIVE,SSID", "device", "wifi").splitlines():
        if line.startswith("yes:"): return line[4:] or "connected"
    return ""


def set_class(widget, name, on):
    if on: widget.add_css_class(name)
    else: widget.remove_css_class(name)


def script_running(basename):
    for entry in os.listdir("/proc"):
        if not entry.isdigit(): continue
        try: argv = open(f"/proc/{entry}/cmdline", "rb").read().decode(errors="replace").split("\0")
        except OSError: continue
        if argv and "python" in argv[0] and any(arg.endswith(basename) for arg in argv[1:]): return True
    return False


def other_panels():
    me = os.getpid(); matches = []
    for entry in os.listdir("/proc"):
        if not entry.isdigit() or int(entry) == me: continue
        try: argv = open(f"/proc/{entry}/cmdline", "rb").read().decode(errors="replace").split("\0")
        except OSError: continue
        if argv and "python" in argv[0] and any(arg.endswith("ccpanel.py") for arg in argv[1:]): matches.append(int(entry))
    return matches


def monitors():
    try:
        data = json.loads(hyprctl("monitors", "-j"))
        return data if isinstance(data, list) else []
    except (TypeError, ValueError):
        return []


class Panel(Adw.ApplicationWindow):
    def __init__(self, app):
        super().__init__(application=app, title="Control Center")
        self.set_decorated(False); self.set_default_size(520, 720)
        self.vol_dragging = False; self.vol_flush = None
        self.state = read_state()
        add_escape_handler(self)
        card = Gtk.Box(orientation=Gtk.Orientation.VERTICAL); card.add_css_class("card")
        self.card = card
        header = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=4); header.add_css_class("hdr")
        title = Gtk.Label(label="󰢻  Control Center"); title.add_css_class("title"); title.set_hexpand(True); title.set_xalign(0)
        focus_dot = Gtk.Label(label="●"); focus_dot.add_css_class("focus-indicator"); focus_dot.set_tooltip_text("Window focused")
        close = Gtk.Button(label="󰅖"); close.add_css_class("gear"); close.set_tooltip_text("Close"); close.connect("clicked", lambda *_: self.close())
        header.append(title); header.append(focus_dot); header.append(close)
        card.append(header); card.append(Gtk.Separator(orientation=Gtk.Orientation.HORIZONTAL))
        self._build_main(card)
        self.set_content(card)
        self._apply_theme_class()
        self.connect("notify::is-active", self._on_active_changed)
        self._on_active_changed(self, None)

    def _page(self, stack, name, title):
        page = Gtk.ScrolledWindow()
        page.set_vexpand(True)
        page.set_policy(Gtk.PolicyType.NEVER, Gtk.PolicyType.AUTOMATIC)
        body = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
        stack.add_titled(page, name, title)
        page.set_child(body)
        return body

    def _build_main(self, card):
        stack = Gtk.Stack()
        stack.set_vexpand(True)
        stack.set_transition_type(Gtk.StackTransitionType.CROSSFADE)
        switcher = Gtk.StackSwitcher()
        switcher.set_stack(stack)
        switcher.set_halign(Gtk.Align.CENTER)
        switcher.add_css_class("stack-switcher")
        card.append(switcher)
        card.append(Gtk.Separator(orientation=Gtk.Orientation.HORIZONTAL))

        quick = self._page(stack, "quick", "Quick")
        display = self._page(stack, "display", "Display")
        desktop = self._page(stack, "desktop", "Desktop")
        power = self._page(stack, "power", "Power")
        self._build_quick(quick)
        self._build_displays(display)
        self._build_appearance(desktop)
        self._build_bar(desktop)
        self._build_power(power)
        card.append(stack)

    def _build_quick(self, body):
        self._section(body, "RADIOS")
        tiles = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8, homogeneous=True); tiles.add_css_class("tiles")
        self.wifi_tile = self._tile(tiles, "󰖪", "Wi-Fi", self._on_wifi); self.bt_tile = self._tile(tiles, "󰂯", "Bluetooth", self._on_bt); self.air_tile = self._tile(tiles, "󰀝", "Airplane", self._on_air)
        body.append(tiles)
        self._section(body, "OUTPUT")
        vrow = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=6); vrow.add_css_class("vrow"); self.vrow = vrow
        self.vol_icon = Gtk.Label(label="󰕾"); self.vol_icon.add_css_class("name"); vrow.append(self.vol_icon)
        self.vol_scale = Gtk.Scale.new_with_range(Gtk.Orientation.HORIZONTAL, 0, MAX_VOL, 1)
        self.vol_scale.set_draw_value(False)
        self.vol_scale.set_hexpand(True)
        use_step_increment_for_mouse_wheel(self.vol_scale)
        self.vol_scale.connect("value-changed", self._on_vol)
        vrow.append(self.vol_scale)
        self.vol_pct = Gtk.Label(xalign=1); self.vol_pct.add_css_class("pct"); vrow.append(self.vol_pct)
        self.vol_mute = Gtk.ToggleButton(label="󰕾"); self.vol_mute.add_css_class("mute"); self.vol_mute.connect("toggled", self._set_mute); vrow.append(self.vol_mute); body.append(vrow)
        self._section(body, "PANELS")
        launch_row = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8, homogeneous=True); launch_row.add_css_class("launch-row")
        for text, path in DETAIL_PANELS:
            button = Gtk.Button(label=text); button.add_css_class("launch"); button.connect("clicked", lambda *_a, p=path: self._open_detail(p)); launch_row.append(button)
        body.append(launch_row)
        shortcut = Gtk.Button(label="󰌌  Super Shortcuts"); shortcut.add_css_class("launch"); shortcut.connect("clicked", lambda *_: self._open_detail(SHORTCUT_PANEL)); row = Gtk.Box(); row.add_css_class("launch-row"); row.append(shortcut); body.append(row)

    def _build_power(self, body):
        self._section(body, "SESSION")
        action_row = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8, homogeneous=True); action_row.add_css_class("act-row")
        self._action(action_row, "󰌾", "lock", "hyprlock", False); self._action(action_row, "󰈲", "suspend", "systemctl suspend"); self._action(action_row, "󰋊", "hibernate", "systemctl hibernate"); self._action(action_row, "󰗽", "log out", "hyprctl dispatch hl.dsp.exit()"); self._action(action_row, "󰜉", "restart", "systemctl reboot"); self._action(action_row, "󰐥", "power off", "systemctl poweroff")
        body.append(action_row)

    def _build_displays(self, body):
        self._section(body, "DISPLAYS")
        self.monitor_rows = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
        body.append(self.monitor_rows)
        refresh_row = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=6); refresh_row.add_css_class("setting-row")
        refresh_btn = Gtk.Button(label="󰑓  Refresh"); refresh_btn.add_css_class("setting"); refresh_btn.connect("clicked", lambda *_: self._refresh_monitors())
        detect_btn = Gtk.Button(label="󰍺  Auto-detect"); detect_btn.add_css_class("setting"); detect_btn.connect("clicked", lambda *_: self._auto_detect())
        refresh_row.append(refresh_btn); refresh_row.append(detect_btn)
        body.append(refresh_row)
        self.monitor_status = Gtk.Label(label="", xalign=0); self.monitor_status.add_css_class("status"); body.append(self.monitor_status)
        self._refresh_monitors()

    def _refresh_monitors(self):
        while child := self.monitor_rows.get_first_child(): self.monitor_rows.remove(child)
        data = monitors()
        if not data:
            self.monitor_status.set_text("No monitor data available"); self.monitor_status.add_css_class("error"); return
        for monitor in data:
            self._monitor_row(monitor)

    def _monitor_row(self, monitor):
        name = str(monitor.get("name", "")); row = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=3); row.add_css_class("monitor-row")
        desc = str(monitor.get("description", "")); pw, ph = monitor.get("physicalWidth", 0), monitor.get("physicalHeight", 0)
        top = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=6)
        label = Gtk.Label(label=name, xalign=0); label.add_css_class("monitor-name"); top.append(label)
        mode = str(monitor.get("currentFormat", "")) or f"{monitor.get('width', '?')}×{monitor.get('height', '?')}"
        res_info = f"{monitor.get('width', '?')}×{monitor.get('height', '?')}@{monitor.get('refreshRate', 60):.0f}Hz"
        extra = f"  ({pw}×{ph}mm)" if pw and ph else ""
        info = Gtk.Label(label=f"{res_info}  {monitor.get('scale', 1):g}×  @ {monitor.get('x', 0)},{monitor.get('y', 0)}{extra}", xalign=0)
        info.add_css_class("hint"); info.set_hexpand(True); top.append(info)
        focused = monitor.get("focused", False)
        if focused:
            focus_lbl = Gtk.Label(label="★"); focus_lbl.add_css_class("monitor-name"); top.append(focus_lbl)
        disabled = monitor.get("disabled", False)
        if disabled:
            off_lbl = Gtk.Label(label="OFF"); off_lbl.add_css_class("status"); top.append(off_lbl)
        row.append(top)
        # Mode selector
        modes = list(monitor.get("availableModes", []))
        if modes:
            mode_row = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=5)
            mode_combo = Gtk.ComboBoxText()
            current_w, current_h, current_hz = monitor.get("width", 0), monitor.get("height", 0), monitor.get("refreshRate", 60)
            current_mode_str = f"{current_w}x{current_h}@{current_hz:.2f}Hz"
            best_idx = 0
            for i, m in enumerate(modes):
                mode_combo.append(m, m)
                if m == current_mode_str: best_idx = i
            # Fallback: find closest match by resolution+refresh if exact match fails
            if best_idx == 0 and current_mode_str not in modes:
                def _mode_dist(mode_str):
                    try:
                        res, hz_part = mode_str.split("@")
                        w2, h2 = (int(x) for x in res.split("x"))
                        hz2 = float(hz_part.rstrip("Hz"))
                        return abs(w2 - current_w) + abs(h2 - current_h) + abs(hz2 - current_hz) * 0.01
                    except (ValueError, AttributeError):
                        return 99999
                best_idx = min(range(len(modes)), key=lambda i: _mode_dist(modes[i]))
            mode_combo.set_active(best_idx)
            mode_apply = Gtk.Button(label="Set Mode"); mode_apply.add_css_class("setting")
            mode_apply.connect("clicked", lambda *_a, n=name, mc=mode_combo: self._apply_mode(n, mc))
            mode_row.append(Gtk.Label(label="Mode")); mode_row.append(mode_combo); mode_row.append(mode_apply)
            row.append(mode_row)
        # Scale, position, toggles
        controls = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=5)
        scale = Gtk.ComboBoxText(); choices = [(0.8, "80%"), (0.9, "90%"), (1.0, "100%"), (1.1, "110%"), (1.25, "125%"), (1.5, "150%"), (1.75, "175%"), (2.0, "200%")]
        current = float(monitor.get("scale", 1)); selected = min(range(len(choices)), key=lambda i: abs(choices[i][0] - current))
        for value, text in choices: scale.append(str(value), text)
        scale.set_active(selected)
        x = Gtk.SpinButton.new_with_range(-10000, 10000, 1); x.set_value(float(monitor.get("x", 0))); x.set_width_chars(6)
        y = Gtk.SpinButton.new_with_range(-10000, 10000, 1); y.set_value(float(monitor.get("y", 0))); y.set_width_chars(6)
        apply_button = Gtk.Button(label="Apply"); apply_button.add_css_class("setting")
        apply_button.connect("clicked", lambda *_a, n=name, s=scale, xx=x, yy=y: self._apply_monitor(n, s, xx, yy))
        controls.append(Gtk.Label(label="Scale")); controls.append(scale); controls.append(Gtk.Label(label="X")); controls.append(x); controls.append(Gtk.Label(label="Y")); controls.append(y); controls.append(apply_button)
        # VRR toggle
        vrr = Gtk.CheckButton(label="VRR"); vrr.set_active(monitor.get("vrr", False)); vrr.add_css_class("setting")
        vrr.connect("toggled", lambda b, n=name: self._toggle_vrr(n, b.get_active()))
        controls.append(vrr)
        row.append(controls)
        self.monitor_rows.append(row)

    def _apply_monitor(self, name, scale_box, x_spin, y_spin):
        current = next((item for item in monitors() if item.get("name") == name), None)
        if not current: return self._status("Monitor is no longer available", True)
        try: scale = float(scale_box.get_active_id()); x = int(x_spin.get_value()); y = int(y_spin.get_value())
        except (TypeError, ValueError): return self._status("Invalid monitor values", True)
        if not 0.5 <= scale <= 3: return self._status("Scale must be between 50% and 300%", True)
        mode = f"{int(current.get('width', 0))}x{int(current.get('height', 0))}@{float(current.get('refreshRate', 60)):g}"
        vrr = "true" if current.get("vrr", False) else "false"
        lua = f'hl.monitor({{output="{name}",mode="{mode}",position="{x}x{y}",scale={scale:g},vrr={vrr}}})'
        hyprctl("eval", lua)
        after = next((item for item in monitors() if item.get("name") == name), None)
        if not after or abs(float(after.get("scale", 0)) - scale) > 0.01 or int(after.get("x", 0)) != x or int(after.get("y", 0)) != y:
            return self._status("Hyprland did not accept that monitor change", True)
        self._status(f"Applied {name}: {scale:g}× at {x},{y}")
        safe_name = re.sub(r"[^A-Za-z0-9_-]", "_", name)
        self.state[f"monitor_{safe_name}_scale"] = f"{scale:g}"
        self.state[f"monitor_{safe_name}_x"] = str(x)
        self.state[f"monitor_{safe_name}_y"] = str(y)
        write_state(self.state)
        self._refresh_monitors()

    def _apply_mode(self, name, mode_combo):
        mode_id = mode_combo.get_active_id()
        if not mode_id: return self._status("Select a mode first", True)
        current = next((item for item in monitors() if item.get("name") == name), None)
        if not current: return self._status("Monitor is no longer available", True)
        x, y, scale = int(current.get("x", 0)), int(current.get("y", 0)), float(current.get("scale", 1))
        vrr = "true" if current.get("vrr", False) else "false"
        lua = f'hl.monitor({{output="{name}",mode="{mode_id}",position="{x}x{y}",scale={scale:g},vrr={vrr}}})'
        hyprctl("eval", lua)
        after = next((item for item in monitors() if item.get("name") == name), None)
        if not after: return self._status("Monitor disappeared after mode change", True)
        actual_w, actual_h, actual_hz = after.get("width", 0), after.get("height", 0), after.get("refreshRate", 60)
        # Parse the requested mode to compare
        try:
            req_res, req_hz_part = mode_id.split("@")
            req_w, req_h = (int(v) for v in req_res.split("x"))
            req_hz = float(req_hz_part.rstrip("Hz"))
            if actual_w == req_w and actual_h == req_h and abs(actual_hz - req_hz) < 1:
                self._status(f"{name}: switched to {mode_id}")
            else:
                self._status(f"Mode set but got {actual_w}x{actual_h}@{actual_hz:.0f}Hz", True)
        except (ValueError, AttributeError):
            self._status(f"{name}: mode applied (verify manually)")
        self._refresh_monitors()

    def _toggle_vrr(self, name, enabled):
        current = next((item for item in monitors() if item.get("name") == name), None)
        if not current: return
        mode = f"{int(current.get('width', 0))}x{int(current.get('height', 0))}@{float(current.get('refreshRate', 60)):g}"
        x, y, scale = int(current.get("x", 0)), int(current.get("y", 0)), float(current.get("scale", 1))
        vrr = "true" if enabled else "false"
        lua = f'hl.monitor({{output="{name}",mode="{mode}",position="{x}x{y}",scale={scale:g},vrr={vrr}}})'
        hyprctl("eval", lua)
        self._status(f"{name}: VRR {'on' if enabled else 'off'}")

    def _auto_detect(self):
        hyprctl("eval", 'hl.monitor({output="preferred",mode="preferred",position="auto",scale=1})')
        self._status("Auto-detect applied"); self._refresh_monitors()

    def _build_appearance(self, body):
        self._section(body, "APPEARANCE")
        row = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8); row.add_css_class("setting-row")
        self.theme_dark = Gtk.ToggleButton(label="󰖔  Dark"); self.theme_light = Gtk.ToggleButton(label="󰖙  Light")
        for button in (self.theme_dark, self.theme_light): button.add_css_class("setting"); row.append(button)
        self.theme_dark.connect("toggled", self._on_dark_toggle)
        self.theme_light.connect("toggled", self._on_light_toggle)
        body.append(row); self._sync_theme_buttons()

    def _on_dark_toggle(self, button):
        if button.get_active() and self.state.get("theme") != "dark":
            self._set_theme("dark")

    def _on_light_toggle(self, button):
        if button.get_active() and self.state.get("theme") != "light":
            self._set_theme("light")

    def _set_theme(self, theme):
        self.state["theme"] = theme; write_state(self.state); self._sync_theme_buttons(); self._apply_theme_class()
        subprocess.Popen(["gsettings", "set", "org.gnome.desktop.interface", "color-scheme", "prefer-light" if theme == "light" else "prefer-dark"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        subprocess.Popen(["gsettings", "set", "org.gnome.desktop.interface", "gtk-theme", "Adwaita" if theme == "light" else "Adwaita-dark"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        self._status(f"Theme: {theme}")

    def _sync_theme_buttons(self):
        dark = self.state.get("theme", "dark") != "light"
        self.theme_dark.handler_block_by_func(self._on_dark_toggle)
        self.theme_light.handler_block_by_func(self._on_light_toggle)
        self.theme_dark.set_active(dark); self.theme_light.set_active(not dark)
        self.theme_dark.handler_unblock_by_func(self._on_dark_toggle)
        self.theme_light.handler_unblock_by_func(self._on_light_toggle)

    def _apply_theme_class(self): set_class(self.card, "light", self.state.get("theme") == "light")

    def _on_active_changed(self, window, _pspec):
        set_class(self.card, "focused", window.is_active())

    def _build_bar(self, body):
        self._section(body, "TOP BAR COMPONENTS")
        grid = Gtk.Grid(column_spacing=6, row_spacing=4); grid.set_margin_start(14); grid.set_margin_end(14)
        for index, (key, label) in enumerate(BAR_COMPONENTS):
            button = Gtk.CheckButton(label=label); button.set_active(self.state.get(key, "1") == "1"); button.add_css_class("setting"); button.connect("toggled", lambda b, k=key: self._set_bar_component(k, b.get_active())); grid.attach(button, index % 2, index // 2, 1, 1)
        body.append(grid)

    def _set_bar_component(self, key, active):
        self.state[key] = "1" if active else "0"; write_state(self.state); self._status("Top bar preferences saved")

    def _section(self, parent, text):
        label = Gtk.Label(label=text, xalign=0); label.add_css_class("section"); parent.append(label)

    def _tile(self, parent, glyph, name, callback):
        button = Gtk.ToggleButton(); button.add_css_class("tile"); button.connect("toggled", callback)
        column = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=2)
        for text, css in ((glyph, "tile-icon"), (name, "tile-name")):
            label = Gtk.Label(label=text); label.add_css_class(css); column.append(label)
        sub = Gtk.Label(label=""); sub.add_css_class("tile-sub"); sub.set_ellipsize(Pango.EllipsizeMode.END); sub.set_max_width_chars(14); column.append(sub)
        button.set_child(column); button.sub = sub; parent.append(button); return button

    def _action(self, parent, glyph, text, command, confirm=True):
        button = Gtk.Button(); button.add_css_class("act")
        column = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=3); icon = Gtk.Label(label=glyph); icon.add_css_class("act-icon"); label = Gtk.Label(label=text); label.add_css_class("act-label"); column.append(icon); column.append(label); button.set_child(column)
        def clicked(*_):
            if not confirm or button.has_css_class("armed"):
                subprocess.Popen(command, shell=True, start_new_session=True); self.close(); return
            button.add_css_class("armed"); label.set_text("sure?")
            def disarm(): button.remove_css_class("armed"); label.set_text(text); return False
            GLib.timeout_add(2500, disarm)
        button.connect("clicked", clicked); parent.append(button)

    def _status(self, text, error=False):
        self.monitor_status.set_text(text); set_class(self.monitor_status, "error", error)

    def refresh(self):
        wifi, bluetooth = wifi_on(), bt_on()
        for tile, callback, active in ((self.wifi_tile, self._on_wifi, wifi), (self.bt_tile, self._on_bt, bluetooth), (self.air_tile, self._on_air, not wifi and not bluetooth)):
            tile.handler_block_by_func(callback); tile.set_active(active); tile.handler_unblock_by_func(callback)
        ssid = wifi_ssid(); self.wifi_tile.sub.set_text(ssid if wifi and ssid else "on" if wifi else "off"); self.bt_tile.sub.set_text("on" if bluetooth else "off"); self.air_tile.sub.set_text("on" if not wifi and not bluetooth else "off")
        volume, muted = sink_volume(), sink_muted(); self.vol_scale.handler_block_by_func(self._on_vol);
        if not self.vol_dragging and self.vol_flush is None: self.vol_scale.set_value(volume)
        self.vol_scale.handler_unblock_by_func(self._on_vol); self.vol_pct.set_text(f"{volume}%"); set_class(self.vol_pct, "hot", volume > HOT_VOL); set_class(self.vol_scale, "hot", volume > HOT_VOL)
        self.vol_mute.handler_block_by_func(self._set_mute); self.vol_mute.set_active(muted); self.vol_mute.handler_unblock_by_func(self._set_mute); self.vol_mute.set_label("󰖁" if muted else "󰕾"); self.vol_icon.set_text("󰖁" if muted else "󰕾"); set_class(self.vrow, "muted", muted)
        return True

    def _on_wifi(self, tile): sh("nmcli", "radio", "wifi", "on" if tile.get_active() else "off"); self.refresh()
    def _on_bt(self, tile): sh("bluetoothctl", "power", "on" if tile.get_active() else "off"); self.refresh()
    def _on_air(self, tile):
        active = tile.get_active(); sh("nmcli", "radio", "wifi", "off" if active else "on"); sh("bluetoothctl", "power", "off" if active else "on"); self.refresh()
    def _on_vol(self, _scale):
        if self.vol_flush: return
        def flush():
            self.vol_flush = None; value = self.vol_scale.get_value(); sh("pactl", "set-sink-volume", "@DEFAULT_SINK@", f"{value:.0f}%"); self.vol_pct.set_text(f"{value:.0f}%"); set_class(self.vol_pct, "hot", value > HOT_VOL); set_class(self.vol_scale, "hot", value > HOT_VOL); return False
        self.vol_flush = GLib.timeout_add(90, flush)
    def _set_mute(self, *_): sh("pactl", "set-sink-mute", "@DEFAULT_SINK@", "toggle"); self.refresh()
    def _open_detail(self, path):
        if not script_running(os.path.basename(path)): subprocess.Popen([path], start_new_session=True)
        self.close()


def main():
    if other_panels():
        for pid in other_panels():
            try: os.kill(pid, 15)
            except OSError: pass
        return
    if not os.path.exists(STATE_PATH): write_state(DEFAULT_STATE)
    install_css(CSS)
    app = Adw.Application(application_id="org.hyprland.ccpanel", flags=Gio.ApplicationFlags.NON_UNIQUE)
    def activate(application):
        panel = Panel(application); panel.present(); place_window(panel, 520, 720, mode="center"); GLib.timeout_add(int(POLL * 1000), panel.refresh); panel.refresh()
    app.connect("activate", activate); app.run(None)

if __name__ == "__main__": main()
