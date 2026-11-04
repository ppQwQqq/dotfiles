#!/usr/bin/env python3
"""Frosted-glass Bluetooth control panel for the waybar bluetooth module."""
import json
import os
import re
import subprocess
import threading

from gtk4_panel import Adw, Gio, GLib, Gtk, add_escape_handler, install_css, place_window, setup_prgname

setup_prgname("btpanel")
POLL = 2.0
MAX_CONTENT_HEIGHT = 540
FONT = '"FiraCode Nerd Font Propo", "Noto Sans CJK SC", sans-serif'
DEV_ICONS = [("audio-headset", "󰋎"), ("audio-headphones", "󰋎"), ("headphone", "󰋎"),
             ("audio-speakers", "󰓻"), ("speaker", "󰓻"), ("mouse", "󰍽"),
             ("keyboard", "󰌌"), ("gamepad", "󰖺"), ("phone", "󰏍"),
             ("computer", "󰌢"), ("laptop", "󰌢"), ("camera", "󰖠"),
             ("watch", "󰦖"), ("wearable", "󰔣")]
CSS = f"""
* {{ font-family: {FONT}; font-size: 13px; outline-width: 0; }}
window, viewport, scrolledwindow {{ background: transparent; }}
.card {{ background: rgba(22,24,33,.72); border: 1px solid rgba(255,255,255,.09); border-radius: 14px; color: #dfe2ee; transition: border-color 200ms ease, box-shadow 200ms ease; }}
.hdr {{ padding: 12px 10px 6px 16px; }} .title {{ font-size: 15px; font-weight: 700; color: #c0caf5; }}
.gear {{ background: transparent; border: none; border-radius: 8px; color: #9aa1b5; padding: 2px 6px; font-size: 15px; }}
.gear:hover {{ background: rgba(255,255,255,.10); color: #dfe2ee; }} separator {{ background: rgba(255,255,255,.07); min-height: 1px; }}
.section {{ color: #9aa1b5; font-size: 11px; font-weight: 700; padding: 10px 16px 4px; }}
.row {{ padding: 4px 8px 4px 10px; border-radius: 10px; }} .row:hover {{ background: rgba(255,255,255,.06); }}
.dot {{ color: rgba(122,162,247,0); padding: 0 4px; }} .row.default .dot {{ color: #7aa2f7; }}
.name {{ color: #dfe2ee; }} .row.default .name {{ color: #c0caf5; font-weight: 600; }}
.sig {{ color: #b7bdd1; padding-right: 4px; }} .status {{ color: #9aa1b5; }} .status.fail {{ color: #f7768e; }}
.empty {{ color: #9aa1b5; padding: 2px 16px 8px; }} switch {{ border-radius: 12px; min-width: 38px; min-height: 20px; background: rgba(255,255,255,.12); }}
switch slider {{ min-width: 16px; min-height: 16px; border-radius: 11px; background: #b7bdd1; margin: 2px; }} switch:checked {{ background: #7aa2f7; }}
.card.focused {{ border-color: rgba(122,162,247,.50); box-shadow: 0 0 12px 2px rgba(122,162,247,.18); }}
.card.light.focused {{ border-color: rgba(122,162,247,.50); box-shadow: 0 0 12px 2px rgba(122,162,247,.15); }}
.focus-indicator {{ font-size: 9px; color: #7aa2f7; padding: 0 4px; opacity: 0; transition: opacity 200ms ease; }}
.focused .focus-indicator {{ opacity: 1; }}
"""


def sh(*cmd):
    try:
        return subprocess.run(cmd, capture_output=True, text=True, timeout=3).stdout.strip()
    except Exception:
        return ""


def run(*cmd, timeout=60):
    try:
        return subprocess.run(cmd, capture_output=True, text=True, timeout=timeout)
    except Exception as exc:
        class Result:
            returncode = 1
            stderr = str(exc)
        return Result()


def adapter_state():
    info = {}
    for line in sh("bluetoothctl", "show").splitlines():
        if ":" in line and not line.lstrip().startswith("Controller"):
            key, value = line.strip().split(":", 1)
            info[key.strip()] = value.strip()
    return info


def bt_devices():
    result = []
    for line in sh("bluetoothctl", "devices").splitlines():
        parts = line.split(" ", 2)
        if len(parts) == 3 and parts[0] == "Device":
            result.append({"mac": parts[1], "name": parts[2] or parts[1]})
    return result


def bt_info(mac):
    info = {}
    for line in sh("bluetoothctl", "info", mac).splitlines():
        if ":" in line and not line.lstrip().startswith("Device"):
            key, value = line.strip().split(":", 1)
            info[key.strip()] = value.strip()
    return info


ICON_CACHE = {}
def dev_icon(mac, info, name):
    if mac in ICON_CACHE:
        return ICON_CACHE[mac]
    low = f"{info.get('Icon', '')} {name}".lower()
    glyph = next((glyph for key, glyph in DEV_ICONS if key in low), "󰂱")
    ICON_CACHE[mac] = glyph
    return glyph


def dev_battery(info):
    match = re.search(r"\((\d+)\s*%\)", info.get("Battery Percentage", ""))
    return int(match.group(1)) if match else None


def set_class(widget, name, on):
    if on:
        widget.add_css_class(name)
    else:
        widget.remove_css_class(name)


class Panel(Adw.ApplicationWindow):
    def __init__(self, application):
        super().__init__(application=application, title="Bluetooth")
        self.set_decorated(False)
        self.set_default_size(470, -1)
        self.busy = {}
        self.failed = None
        add_escape_handler(self)
        card = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=0); card.add_css_class("card")
        header = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=4); header.add_css_class("hdr")
        title = Gtk.Label(label="󰂱  Bluetooth", xalign=0); title.add_css_class("title"); title.set_hexpand(True); header.append(title)
        self._header_button(header, "󰐋", "Scan for devices", self._on_scan)
        self._header_button(header, "󰒓", "Open blueman-manager", lambda *_: subprocess.Popen(["blueman-manager"], start_new_session=True))
        focus_dot = Gtk.Label(label="●"); focus_dot.add_css_class("focus-indicator"); focus_dot.set_tooltip_text("Window focused"); header.append(focus_dot)
        self._header_button(header, "󰅖", "Close", lambda *_: self.close())
        card.append(header); card.append(Gtk.Separator(orientation=Gtk.Orientation.HORIZONTAL))
        scroll = Gtk.ScrolledWindow(); scroll.set_policy(Gtk.PolicyType.NEVER, Gtk.PolicyType.NEVER); scroll.set_propagate_natural_height(True); scroll.set_max_content_height(MAX_CONTENT_HEIGHT)
        body = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=0); scroll.set_child(body)
        toggle = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8); toggle.add_css_class("row")
        name = Gtk.Label(label="󰂯  Bluetooth", xalign=0); name.add_css_class("name"); toggle.append(name)
        self.radio_state = Gtk.Label(xalign=1); self.radio_state.add_css_class("status"); self.radio_state.set_hexpand(True); toggle.append(self.radio_state)
        self.radio_switch = Gtk.Switch(); self.radio_switch.connect("notify::active", self._on_radio); toggle.append(self.radio_switch); body.append(toggle)
        self.off_hint = Gtk.Label(label="Bluetooth is off", xalign=0); self.off_hint.add_css_class("empty"); body.append(self.off_hint)
        self.dev_sec = self._section(body, "DEVICES", "no paired devices")
        self.near_sec = self._section(body, "NEARBY", ""); self.near_sec.set_visible(False)
        card.append(scroll); self.set_content(card)
        self.connect("notify::is-active", self._on_active_changed)
        self._on_active_changed(self, None)

    def _on_active_changed(self, window, _pspec):
        set_class(self.get_content(), "focused", window.is_active())

    @staticmethod
    def _header_button(parent, glyph, tooltip, callback):
        button = Gtk.Button(label=glyph); button.set_tooltip_text(tooltip); button.add_css_class("gear"); button.connect("clicked", callback); parent.append(button)

    @staticmethod
    def _children(widget):
        child = widget.get_first_child()
        while child:
            next_child = child.get_next_sibling(); yield child; child = next_child

    @staticmethod
    def _section(parent, title, empty_text):
        holder = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=0); holder.rows = {}
        label = Gtk.Label(label=title, xalign=0); label.add_css_class("section"); holder.append(label)
        empty = Gtk.Label(label=empty_text, xalign=0); empty.add_css_class("empty"); holder.append(empty); holder.empty_label = empty
        parent.append(holder); return holder

    def refresh(self):
        adapter = adapter_state(); powered = adapter.get("Powered") == "yes"; discovering = adapter.get("Discovering") == "yes"
        self.radio_switch.handler_block_by_func(self._on_radio); self.radio_switch.set_active(powered); self.radio_switch.handler_unblock_by_func(self._on_radio)
        self.radio_state.set_text("scanning…" if discovering else "on" if powered else "off"); self.off_hint.set_visible(not powered)
        devices = []
        if powered:
            for device in bt_devices():
                info = bt_info(device["mac"])
                devices.append({"mac": device["mac"], "name": device["name"], "icon": dev_icon(device["mac"], info, device["name"]), "connected": info.get("Connected") == "yes", "paired": info.get("Paired") == "yes", "battery": dev_battery(info)})
        self._sync(self.dev_sec, [d for d in devices if d["paired"] or d["connected"]])
        self._sync(self.near_sec, [d for d in devices if not d["paired"] and not d["connected"]])
        return True

    def _sync(self, section, devices):
        wanted = {device["mac"] for device in devices}
        for mac in list(section.rows):
            if mac not in wanted:
                section.remove(section.rows[mac]["box"]); del section.rows[mac]
        ordered = []
        for device in devices:
            mac = device["mac"]
            if mac not in section.rows:
                section.rows[mac] = self._build_row(device)
            row = section.rows[mac]; ordered.append(row["box"]); row["sig"].set_text(device["icon"]); row["name"].set_text(device["name"])
            row["box"].remove_css_class("default"); row["status"].remove_css_class("fail")
            state = self.busy.get(mac)
            if state: row["status"].set_text(f"{state}…")
            elif mac == self.failed: row["status"].set_text("failed"); row["status"].add_css_class("fail")
            elif device["connected"]:
                row["box"].add_css_class("default"); row["status"].set_text(f"connected 󰁹{device['battery']}%" if device["battery"] is not None else "connected")
            else: row["status"].set_text("")
        for child in list(self._children(section)):
            if child is not section.get_first_child() and child is not section.empty_label: section.remove(child)
        # Keep heading and empty label; append ordered rows after them.
        for child in ordered:
            section.append(child)
        section.empty_label.set_visible(not devices and section is self.dev_sec); section.set_visible(bool(devices) or section is self.dev_sec)

    def _build_row(self, device):
        mac = device["mac"]; row = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=4); row.add_css_class("row")
        dot = Gtk.Label(label="●"); dot.add_css_class("dot"); sig = Gtk.Label(label=device["icon"]); sig.add_css_class("sig")
        name = Gtk.Label(label=device["name"], ellipsize=True, xalign=0); name.set_max_width_chars(22); name.add_css_class("name"); name.set_hexpand(True)
        status = Gtk.Label(xalign=1); status.add_css_class("status")
        inner = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=0); inner.append(dot); inner.append(sig); inner.append(name); inner.set_hexpand(True)
        click = Gtk.GestureClick(); click.connect("released", lambda *_: self._on_pick(mac)); inner.add_controller(click)
        row.append(inner); row.append(status)
        return {"box": row, "sig": sig, "name": name, "status": status}

    def _on_pick(self, mac):
        if mac in self.busy: return
        self.failed = None; info = bt_info(mac)
        if info.get("Connected") == "yes": run("bluetoothctl", "disconnect", mac, timeout=10); self.refresh()
        elif info.get("Paired") == "yes": self._act(mac, "connecting", [("connect", 15)])
        else: self._act(mac, "pairing", [("pair", 30), ("trust", 5), ("connect", 15)])

    def _act(self, mac, label, steps):
        self.busy[mac] = label; self.refresh()
        def work():
            ok = all(run("bluetoothctl", command, mac, timeout=timeout).returncode == 0 for command, timeout in steps)
            GLib.idle_add(self._act_done, mac, ok)
        threading.Thread(target=work, daemon=True).start()

    def _act_done(self, mac, ok):
        self.busy.pop(mac, None); self.failed = None if ok else mac; self.refresh(); return False

    def _on_radio(self, switch, _param):
        run("bluetoothctl", "power", "on" if switch.get_active() else "off", timeout=5); self.refresh()

    def _on_scan(self, *_args):
        if adapter_state().get("Powered") == "yes":
            threading.Thread(target=lambda: run("bluetoothctl", "--timeout", "12", "scan", "on", timeout=20), daemon=True).start()
            for _ in range(6): GLib.timeout_add(2000, self.refresh)


def other_panels():
    me = os.getpid(); pids = []
    for entry in os.listdir("/proc"):
        if not entry.isdigit() or int(entry) == me: continue
        try:
            with open(f"/proc/{entry}/cmdline", "rb") as handle: argv = handle.read().decode(errors="replace").split("\0")
        except OSError: continue
        if argv and "python" in argv[0] and any(arg.endswith("btpanel.py") for arg in argv[1:]): pids.append(int(entry))
    return pids


def main():
    others = other_panels()
    if others:
        for pid in others:
            try: os.kill(pid, 15)
            except OSError: pass
        return
    install_css(CSS); app = Adw.Application(application_id="org.hyprland.btpanel", flags=Gio.ApplicationFlags.NON_UNIQUE)
    def activate(application):
        panel = Panel(application); panel.present(); place_window(panel, 470, 300, right_offset=984); GLib.timeout_add(int(POLL * 1000), panel.refresh); panel.refresh(); panel._on_scan()
    app.connect("activate", activate); app.run(None)


if __name__ == "__main__": main()
