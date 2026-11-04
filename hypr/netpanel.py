#!/usr/bin/env python3
"""Frosted-glass network control panel for the waybar network module."""
import json
import os
import subprocess
import threading

from gtk4_panel import Adw, Gio, GLib, Gtk, add_escape_handler, install_css, place_window, setup_prgname

setup_prgname("netpanel")

POLL = 3.0
MAX_CONTENT_HEIGHT = 540
FONT = '"FiraCode Nerd Font Propo", "Noto Sans CJK SC", sans-serif'
SIGNAL_GLYPHS = [(75, "󰤨"), (55, "󰤦"), (35, "󰤤"), (15, "󰤢"), (0, "󰤟")]

CSS = f"""
* {{ font-family: {FONT}; font-size: 13px; outline-width: 0; }}
window, viewport, scrolledwindow {{ background: transparent; }}
.card {{ background: rgba(22,24,33,.72); border: 1px solid rgba(255,255,255,.09); border-radius: 14px; color: #dfe2ee; transition: border-color 200ms ease, box-shadow 200ms ease; }}
.hdr {{ padding: 12px 10px 6px 16px; }}
.title {{ font-size: 15px; font-weight: 700; color: #c0caf5; }}
.gear {{ background: transparent; border: none; border-radius: 8px; color: #9aa1b5; padding: 2px 6px; font-size: 15px; }}
.gear:hover {{ background: rgba(255,255,255,.10); color: #dfe2ee; }}
separator {{ background: rgba(255,255,255,.07); min-height: 1px; }}
.section {{ color: #9aa1b5; font-size: 11px; font-weight: 700; padding: 10px 16px 4px; }}
.row {{ padding: 4px 8px 4px 10px; border-radius: 10px; }}
.row:hover {{ background: rgba(255,255,255,.06); }}
.dot {{ color: rgba(122,162,247,0); padding: 0 4px; }}
.row.default .dot {{ color: #7aa2f7; }}
.name {{ color: #dfe2ee; }}
.row.default .name {{ color: #c0caf5; font-weight: 600; }}
.row.muted .name, .row.muted .sig {{ color: #9aa1b5; }}
.sig {{ color: #b7bdd1; padding-right: 4px; }}
.lock {{ color: #9aa1b5; font-size: 11px; }}
switch {{ background: rgba(255,255,255,.08); border: 1px solid rgba(255,255,255,.08); border-radius: 12px; }}
switch:checked {{ background: rgba(122,162,247,.45); }}
switch slider {{ background: #c0caf5; border-radius: 10px; padding: 0; min-width: 18px; min-height: 18px; margin: 2px; }}
switch:disabled {{ opacity: .45; }}
.status {{ color: #9aa1b5; }}
.status.fail {{ color: #f7768e; }}
.empty {{ color: #9aa1b5; padding: 2px 16px 8px; }}
.auth {{ padding: 2px 8px 6px 30px; }}
.entry {{ background: rgba(255,255,255,.06); border: 1px solid rgba(255,255,255,.10); border-radius: 8px; padding: 4px 8px; color: #dfe2ee; caret-color: #7aa2f7; }}
.entry:focus {{ border-color: rgba(122,162,247,.60); }}
.btn {{ background: rgba(122,162,247,.18); border: none; border-radius: 8px; color: #c0caf5; padding: 4px 12px; font-weight: 600; }}
.btn:hover {{ background: rgba(122,162,247,.32); }}
.card.focused {{ border-color: rgba(122,162,247,.50); box-shadow: 0 0 12px 2px rgba(122,162,247,.18); }}
.card.light.focused {{ border-color: rgba(122,162,247,.50); box-shadow: 0 0 12px 2px rgba(122,162,247,.15); }}
.focus-indicator {{ font-size: 9px; color: #7aa2f7; padding: 0 4px; opacity: 0; transition: opacity 200ms ease; }}
.focused .focus-indicator {{ opacity: 1; }}
"""


def sh(*cmd):
    try:
        return subprocess.run(cmd, capture_output=True, text=True, timeout=2).stdout.strip()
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


def signal_glyph(strength):
    for threshold, glyph in SIGNAL_GLYPHS:
        if strength >= threshold:
            return glyph
    return "󰤟"


def unescape(field):
    return field.replace("\\:", ":").replace("\\\\", "\\")


def wifi_devices():
    out = sh("nmcli", "-t", "-f", "DEVICE,TYPE", "device")
    return [line.split(":", 1)[0] for line in out.splitlines()
            if ":wifi" in line and "p2p" not in line]


def wifi_nets():
    out = sh("nmcli", "-t", "-f", "IN-USE,SSID,SIGNAL,SECURITY",
             "device", "wifi", "list", "--rescan", "no")
    best = {}
    for line in out.splitlines():
        parts = line.split(":")
        if len(parts) < 4:
            continue
        in_use, ssid, signal = parts[0], unescape(parts[1]), parts[2]
        if not ssid:
            continue
        try:
            signal = int(signal or 0)
        except ValueError:
            signal = 0
        net = {"ssid": ssid, "signal": signal,
               "secured": bool(":".join(parts[3:]).strip()),
               "in_use": in_use == "*"}
        old = best.get(ssid)
        if old is None or net["in_use"] or (not old["in_use"] and signal > old["signal"]):
            best[ssid] = net
    return sorted(best.values(), key=lambda n: (not n["in_use"], -n["signal"], n["ssid"]))


def known_map():
    """{ssid: profile-name} for saved wifi profiles. Profiles are matched by
    their 802-11-wireless.ssid (NOT the profile name — nmcli device wifi
    connect happily creates "SSID 1" clones). When duplicates exist, the
    profile with the newest connection.timestamp wins: the one that last
    actually connected."""
    best = {}
    for line in sh("nmcli", "-t", "-f", "NAME,TYPE,TIMESTAMP",
                   "connection", "show").splitlines():
        try:
            name_raw, ctype, ts_raw = line.rsplit(":", 2)
        except ValueError:
            continue
        if ctype != "802-11-wireless":
            continue
        name = unescape(name_raw)
        ssid = unescape(sh("nmcli", "-g", "802-11-wireless.ssid",
                           "connection", "show", name))
        if not ssid:
            continue
        try:
            ts = float(ts_raw)
        except ValueError:
            ts = 0.0
        if ssid not in best or ts > best[ssid][1]:
            best[ssid] = (name, ts)
    return {ssid: name for ssid, (name, _ts) in best.items()}


def set_class(widget, name, on):
    if on:
        widget.add_css_class(name)
    else:
        widget.remove_css_class(name)


def wired_rows():
    out = sh("nmcli", "-t", "-f", "DEVICE,TYPE,STATE", "device")
    rows = []
    for line in out.splitlines():
        dev, dtype, state = (line.split(":", 2) + ["", "", ""])[:3]
        if dtype == "ethernet":
            rows.append({"dev": dev, "state": state,
                         "ip": sh("nmcli", "-g", "IP4.ADDRESS", "device", "show", dev)})
    return rows


class Panel(Adw.ApplicationWindow):
    def __init__(self, application):
        super().__init__(application=application, title="Network")
        self.set_decorated(False)
        self.set_default_size(470, -1)
        self.auth_for = None
        self.auth_box = None
        self.auth_entry = None
        self.connecting = None
        self.failed = None
        self.wired_pending = {}
        self.failed_wired = None
        add_escape_handler(self)

        card = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=0)
        card.add_css_class("card")
        hdr = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=4)
        hdr.add_css_class("hdr")
        title = Gtk.Label(label="󰛳  Network", xalign=0)
        title.add_css_class("title")
        title.set_hexpand(True)
        hdr.append(title)
        self._header_button(hdr, "󰐋", "Rescan Wi-Fi", self._on_rescan)
        self._header_button(hdr, "󰒓", "Open nm-connection-editor",
                             lambda *_: subprocess.Popen(["nm-connection-editor"], start_new_session=True))
        focus_dot = Gtk.Label(label="●"); focus_dot.add_css_class("focus-indicator"); focus_dot.set_tooltip_text("Window focused"); hdr.append(focus_dot)
        self._header_button(hdr, "󰅖", "Close", lambda *_: self.close())
        card.append(hdr)
        card.append(Gtk.Separator(orientation=Gtk.Orientation.HORIZONTAL))

        scroll = Gtk.ScrolledWindow()
        scroll.set_policy(Gtk.PolicyType.NEVER, Gtk.PolicyType.NEVER)
        scroll.set_propagate_natural_height(True)
        scroll.set_max_content_height(MAX_CONTENT_HEIGHT)
        body = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=0)
        scroll.set_child(body)
        self.wifi_sec = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=0)
        self._section_label(self.wifi_sec, "WI-FI")
        toggle = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        toggle.add_css_class("row")
        name = Gtk.Label(label="󰖪  Wi-Fi", xalign=0)
        name.add_css_class("name")
        toggle.append(name)
        self.wifi_state = Gtk.Label(xalign=1)
        self.wifi_state.add_css_class("status")
        self.wifi_state.set_hexpand(True)
        toggle.append(self.wifi_state)
        self.wifi_switch = Gtk.Switch()
        self.wifi_switch.connect("notify::active", self._on_radio)
        toggle.append(self.wifi_switch)
        self.wifi_sec.append(toggle)
        self.wifi_list_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=0)
        self.wifi_list_box.rows = {}
        self.wifi_sec.append(self.wifi_list_box)
        self.wifi_hint = Gtk.Label(label="Wi-Fi is off", xalign=0)
        self.wifi_hint.add_css_class("empty")
        self.wifi_sec.append(self.wifi_hint)
        body.append(self.wifi_sec)

        self.wired_sec = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=0)
        self._section_label(self.wired_sec, "WIRED")
        self.wired_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=0)
        self.wired_box.rows = {}
        self.wired_sec.append(self.wired_box)
        body.append(self.wired_sec)
        card.append(scroll)
        self.set_content(card)
        self.connect("notify::is-active", self._on_active_changed)
        self._on_active_changed(self, None)

    def _on_active_changed(self, window, _pspec):
        set_class(self.get_content(), "focused", window.is_active())

    @staticmethod
    def _header_button(parent, glyph, tooltip, callback):
        button = Gtk.Button(label=glyph)
        button.set_tooltip_text(tooltip)
        button.add_css_class("gear")
        button.connect("clicked", callback)
        parent.append(button)

    @staticmethod
    def _section_label(parent, text):
        label = Gtk.Label(label=text, xalign=0)
        label.add_css_class("section")
        parent.append(label)

    @staticmethod
    def _children(widget):
        child = widget.get_first_child()
        while child:
            next_child = child.get_next_sibling()
            yield child
            child = next_child

    def refresh(self):
        radio_on = sh("nmcli", "radio", "wifi") == "enabled"
        self.wifi_switch.handler_block_by_func(self._on_radio)
        self.wifi_switch.set_active(radio_on)
        self.wifi_switch.handler_unblock_by_func(self._on_radio)
        self.wifi_state.set_text("on" if radio_on else "off")
        self.wifi_hint.set_visible(not radio_on)
        self._sync(wifi_nets() if radio_on else [], known_map())

        self._sync_wired(wired_rows())
        return True

    def _sync_wired(self, wired):
        """Update per-device rows in place (persistent widgets — rebuilding
        under a live Gtk.Switch fights the user's hand)."""
        box = self.wired_box
        want = {item["dev"] for item in wired}
        for dev in list(box.rows):
            if dev not in want:
                box.remove(box.rows[dev]["box"])
                del box.rows[dev]
        for item in wired:
            dev, state = item["dev"], item["state"]
            if dev not in box.rows:
                box.rows[dev] = self._build_wired_row(dev)
            row = box.rows[dev]
            on = state.startswith("connected")
            # unmanaged/unavailable (no cable, soft-blocked) can't be toggled on
            alive = state not in ("unavailable", "unmanaged")
            row["box"].set_sensitive(alive)
            row["status"].remove_css_class("fail")
            pending = self.wired_pending.get(dev)
            if pending:
                row["status"].set_text(pending)
            elif self.failed_wired and self.failed_wired[0] == dev:
                err = self.failed_wired[2]
                row["status"].set_text(("failed: " + err[:46]) if err else "failed")
                row["status"].add_css_class("fail")
                self.failed_wired = None
            elif on:
                row["status"].set_text(item["ip"] or "connected")
            else:
                row["status"].set_text("connecting…" if state.startswith("connecting")
                                       else (state or "disconnected"))
            row["sw"].handler_block_by_func(self._on_wired)
            row["sw"].set_active(on)
            row["sw"].handler_unblock_by_func(self._on_wired)
        self.wired_sec.set_visible(bool(wired))

    def _build_wired_row(self, dev):
        row = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=6)
        row.add_css_class("row")
        icon = Gtk.Label(label="󰈀"); icon.add_css_class("sig")
        name = Gtk.Label(label=dev, xalign=0); name.add_css_class("name"); name.set_hexpand(True)
        status = Gtk.Label(xalign=1); status.add_css_class("status")
        switch = Gtk.Switch(); switch.set_valign(Gtk.Align.CENTER)
        switch.set_tooltip_text(f"connect / disconnect {dev}")
        switch.connect("notify::active", self._on_wired, dev)
        row.append(icon); row.append(name); row.append(status); row.append(switch)
        self.wired_box.append(row)
        return {"box": row, "status": status, "sw": switch}

    def _on_wired(self, _switch, _pspec, dev):
        on = self.wired_box.rows[dev]["sw"].get_active()
        self.wired_pending[dev] = "connecting…" if on else "disconnecting…"

        def work():
            result = run("nmcli", "device", "connect" if on else "disconnect",
                         dev, timeout=30)
            GLib.idle_add(self._wired_done, dev, on, result.returncode,
                          (result.stderr or "").strip().splitlines()[-1:])

        threading.Thread(target=work, daemon=True).start()

    def _wired_done(self, dev, on, code, err):
        self.wired_pending.pop(dev, None)
        if code != 0:
            self.failed_wired = (dev, on, err[0] if err else "")
        self.refresh()
        return False

    def _sync(self, nets, known):
        box = self.wifi_list_box
        # Reparenting widgets steals focus, so while the password entry is up
        # we must not reshuffle anything unless the order really changed.
        auth_focus = bool(self.auth_entry and self.auth_entry.has_focus())
        want = {net["ssid"] for net in nets}
        for ssid in list(box.rows):
            if ssid not in want:
                # keep the auth box alive on scan flicker — the user may be
                # mid-typing; closing it would discard the password
                box.remove(box.rows[ssid]["box"])
                del box.rows[ssid]
        ordered = []
        for net in nets:
            ssid = net["ssid"]
            if ssid not in box.rows:
                box.rows[ssid] = self._build_wifi_row(net, known.get(ssid))
            row = box.rows[ssid]
            ordered.append(row["box"])
            row["sig"].set_text(signal_glyph(net["signal"]))
            row["lock"].set_text("󰌾" if net["secured"] else "")
            row["box"].remove_css_class("default")
            if net["in_use"]:
                row["box"].add_css_class("default")
                self.failed = None
            row["status"].remove_css_class("fail")
            if ssid == self.connecting:
                row["status"].set_text("connecting…")
            elif ssid == self.failed:
                row["status"].set_text("failed")
                row["status"].add_css_class("fail")
            else:
                row["status"].set_text("connected" if net["in_use"] else "")
        final = list(ordered)
        if self.auth_box:
            if self.auth_for in box.rows:
                final.insert(final.index(box.rows[self.auth_for]["box"]) + 1,
                             self.auth_box)
            else:
                final.append(self.auth_box)
        if list(self._children(box)) != final:
            for child in list(self._children(box)):
                box.remove(child)
            for child in final:
                box.append(child)
        if auth_focus and self.auth_entry:
            self.auth_entry.grab_focus()

    def _build_wifi_row(self, net, profile):
        ssid = net["ssid"]
        row = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=4)
        row.add_css_class("row")
        dot = Gtk.Label(label="●"); dot.add_css_class("dot")
        sig = Gtk.Label(label=signal_glyph(net["signal"])); sig.add_css_class("sig")
        name = Gtk.Label(label=ssid, ellipsize=True, xalign=0); name.set_max_width_chars(22); name.add_css_class("name"); name.set_hexpand(True)
        status = Gtk.Label(xalign=1); status.add_css_class("status")
        lock = Gtk.Label(label="󰌾" if net["secured"] else ""); lock.add_css_class("lock")
        inner = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=0)
        inner.append(dot); inner.append(sig); inner.append(name); inner.set_hexpand(True)
        click = Gtk.GestureClick(); click.connect("released", lambda *_: self._on_pick(ssid)); inner.add_controller(click)
        row.append(inner); row.append(lock); row.append(status)
        self.wifi_list_box.append(row)
        return {"box": row, "sig": sig, "name": name, "status": status,
                "lock": lock, "secured": net["secured"], "profile": profile}

    def _on_pick(self, ssid):
        if ssid == self.connecting:
            return
        row = self.wifi_list_box.rows.get(ssid)
        if not row:
            return
        profile = row["profile"]
        just_failed = ssid == self.failed
        self.failed = None
        if ssid == self.auth_for:
            return
        if row["secured"] and (not profile or just_failed):
            # a new secured network, or one whose stored password just failed:
            # (re)open the inline auth; _connect then updates the SAME profile
            self._open_auth(ssid)
            return
        self._close_auth()
        if self._is_active(ssid):
            for dev in wifi_devices():
                run("nmcli", "device", "disconnect", dev)
        else:
            self._connect(ssid, profile=profile)

    def _is_active(self, ssid):
        return ssid in {net["ssid"] for net in wifi_nets() if net["in_use"]}

    def _connect(self, ssid, password=None, profile=None):
        """Known networks activate their exact profile (never lets nmcli
        pick — or clone — whichever duplicate it fancies); only truly new
        networks go through `nmcli device wifi connect`."""
        self.connecting = ssid
        def work():
            if profile:
                if password:
                    run("nmcli", "connection", "modify", profile,
                        "802-11-wireless-security.psk", password)
                result = run("nmcli", "connection", "up", profile)
            else:
                cmd = ["nmcli", "device", "wifi", "connect", ssid]
                if password:
                    cmd += ["password", password]
                result = run(*cmd)
            GLib.idle_add(self._connect_done, ssid, result.returncode == 0, result.stderr.strip())
        threading.Thread(target=work, daemon=True).start()

    def _connect_done(self, ssid, ok, _error):
        self.connecting = None
        if not ok:
            self.failed = ssid
        self.refresh()
        return False

    def _open_auth(self, ssid):
        self._close_auth()
        self.auth_for = ssid
        self.auth_box = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=6)
        self.auth_box.add_css_class("auth")
        self.auth_entry = Gtk.Entry()
        self.auth_entry.set_visibility(False)
        self.auth_entry.set_placeholder_text("password")
        self.auth_entry.add_css_class("entry")
        self.auth_entry.set_hexpand(True)
        self.auth_entry.connect("activate", lambda *_: self._auth_go())
        button = Gtk.Button(label="Connect")
        button.add_css_class("btn")
        button.connect("clicked", lambda *_: self._auth_go())
        self.auth_box.append(self.auth_entry); self.auth_box.append(button)
        ref = self.wifi_list_box.rows[ssid]["box"]
        self.wifi_list_box.insert_child_after(self.auth_box, ref)
        self.auth_entry.grab_focus()

    def _auth_go(self):
        ssid = self.auth_for
        password = self.auth_entry.get_text() if self.auth_entry else ""
        if password and ssid:
            profile = (self.wifi_list_box.rows.get(ssid) or {}).get("profile")
            self._close_auth()
            self._connect(ssid, password, profile=profile)

    def _close_auth(self):
        if self.auth_box:
            self.wifi_list_box.remove(self.auth_box)
        self.auth_box = self.auth_entry = self.auth_for = None

    def _on_radio(self, switch, _param):
        run("nmcli", "radio", "wifi", "on" if switch.get_active() else "off")
        self.refresh()

    def _on_rescan(self, *_args):
        if sh("nmcli", "radio", "wifi") == "enabled":
            run("nmcli", "device", "wifi", "rescan", timeout=5)
            GLib.timeout_add(4000, self.refresh)


def other_panels():
    me = os.getpid()
    pids = []
    for entry in os.listdir("/proc"):
        if not entry.isdigit() or int(entry) == me:
            continue
        try:
            with open(f"/proc/{entry}/cmdline", "rb") as handle:
                argv = handle.read().decode(errors="replace").split("\0")
        except OSError:
            continue
        if argv and "python" in argv[0] and any(arg.endswith("netpanel.py") for arg in argv[1:]):
            pids.append(int(entry))
    return pids


def main():
    others = other_panels()
    if others:
        for pid in others:
            try:
                os.kill(pid, 15)
            except OSError:
                pass
        return
    install_css(CSS)
    app = Adw.Application(application_id="org.hyprland.netpanel", flags=Gio.ApplicationFlags.NON_UNIQUE)
    def activate(application):
        panel = Panel(application)
        panel.present()
        place_window(panel, 470, 300, right_offset=500)
        GLib.timeout_add(int(POLL * 1000), panel.refresh)
        panel.refresh()
    app.connect("activate", activate)
    app.run(None)


if __name__ == "__main__":
    main()
