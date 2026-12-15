#!/usr/bin/env python3
"""Frosted-glass volume control panel for the waybar pulseaudio module.

Replaces pavucontrol as the everyday mixer: output / input device picker
with per-device volume and mute, plus per-application streams. pavucontrol
stays one click away (header gear) for profiles and advanced configuration.

- Launched with no args: shows the panel; if another instance is already
  running it is terminated instead, so the waybar click acts as a toggle.
- Close with Esc, the header ✕, Super+Q, or by toggling again from waybar.
  (Auto-close on focus loss is deliberately not used: with follow_mouse the
  compositor bounces focus between the popup and the window under the
  cursor, which made the panel close itself immediately.)
- State comes from `pactl -f json` (PipeWire); changes go back through
  `pactl set-sink/source/sink-input-*`.
"""
import json
import os
import subprocess

import gi
from gtk4_panel import (
    Adw, Gio, GLib, Gtk, add_escape_handler, install_css, place_window,
    setup_prgname, use_step_increment_for_mouse_wheel,
)

# Wayland app_id (and thus the Hyprland window class) comes from the prgname;
# set it before any widget is realized so window rules can match "volpanel".
setup_prgname("volpanel")

POLL = 0.7          # state refresh period (s)
MAX_CONTENT_HEIGHT = 540
MAX_VOL = 150       # slider upper bound, pavucontrol-style
HOT_VOL = 100       # above this the fill turns amber
FONT = '"FiraCode Nerd Font Propo", "Noto Sans CJK SC", sans-serif'

APP_ICONS = [
    ("edge", "󰊘"), ("firefox", "󰈹"), ("chrom", "󰊯"), ("mpv", "󰀝"),
    ("discord", "󰙯"), ("telegram", "󰨞"), ("spotify", "󰓇"), ("steam", "󰓓"),
]

CSS = f"""
* {{
    font-family: {FONT};
    font-size: 13px;
    outline-width: 0;
}}
window {{ background: transparent; }}
viewport, scrolledwindow {{ background: transparent; }}

.card {{
    background: rgba(22, 24, 33, 0.72);
    border: 1px solid rgba(255, 255, 255, 0.09);
    border-radius: 14px;
    color: #dfe2ee;
    transition: border-color 200ms ease, box-shadow 200ms ease;
}}

/* ---- header ---- */
.hdr {{ padding: 12px 14px 6px 16px; }}
.title {{ font-size: 15px; font-weight: 700; color: #c0caf5; }}
.gear {{
    background: transparent; border: none; border-radius: 8px;
    color: #9aa1b5; padding: 2px 6px; font-size: 15px;
}}
.gear:hover {{ background: rgba(255, 255, 255, 0.10); color: #dfe2ee; }}
separator {{ background: rgba(255, 255, 255, 0.07); min-height: 1px; }}

/* ---- sections ---- */
.section {{
    color: #9aa1b5; font-size: 11px; font-weight: 700;
    padding: 10px 16px 4px;
}}

/* ---- rows ---- */
.row {{ padding: 3px 8px 3px 10px; border-radius: 10px; }}
.row:hover {{ background: rgba(255, 255, 255, 0.06); }}
.dot {{ color: rgba(122, 162, 247, 0); padding: 0 6px 0 2px; }}
.row.default .dot {{ color: #7aa2f7; }}
.name {{ color: #dfe2ee; }}
.row.default .name {{ color: #c0caf5; font-weight: 600; }}
.row.muted .name {{ color: #9aa1b5; }}
.empty {{ color: #9aa1b5; padding: 2px 16px 8px; }}

.pct {{ color: #9aa1b5; min-width: 42px; padding: 0 2px; }}
.pct.hot {{ color: #e0af68; }}

.mute {{
    background: transparent; border: none; border-radius: 8px;
    color: #b7bdd1; padding: 2px 5px; font-size: 14px;
}}
.mute:hover {{ background: rgba(255, 255, 255, 0.10); }}
.mute:checked {{ color: #f7768e; }}

/* ---- sliders ---- */
scale {{ padding: 6px 0; background: transparent; }}
scale trough {{
    min-height: 6px; border-radius: 3px;
    background: rgba(255, 255, 255, 0.10);
}}
scale highlight {{ border-radius: 3px; background: #7aa2f7; }}
scale.hot highlight {{ background: #e0af68; }}
scale slider {{
    min-width: 14px; min-height: 14px; margin: -5px -1px;
    border-radius: 7px; background: #c0caf5;
    border: 2px solid #161821;
}}
scale slider:hover {{ background: #ffffff; }}
.card.focused {{ border-color: rgba(122,162,247,.50); box-shadow: 0 0 12px 2px rgba(122,162,247,.18); }}
.card.light.focused {{ border-color: rgba(122,162,247,.50); box-shadow: 0 0 12px 2px rgba(122,162,247,.15); }}
.focus-indicator {{ font-size: 9px; color: #7aa2f7; padding: 0 4px; opacity: 0; transition: opacity 200ms ease; }}
.focused .focus-indicator {{ opacity: 1; }}
"""


def sh(*cmd):
    try:
        return subprocess.run(cmd, capture_output=True, text=True,
                              timeout=1).stdout.strip()
    except Exception:
        return ""


def sh_json(*cmd):
    try:
        return json.loads(subprocess.run(cmd, capture_output=True, text=True,
                                         timeout=1).stdout)
    except Exception:
        return []


def pct(entry):
    """volume percent (int) from a pactl volume dict."""
    try:
        return int(entry["volume"]["front-left"]["value_percent"].rstrip("%"))
    except (KeyError, ValueError, TypeError):
        return 0


def is_muted(entry):
    return bool(entry.get("mute", entry.get("muted", False)))


def app_icon(name):
    low = (name or "").lower()
    for key, icon in APP_ICONS:
        if key in low:
            return icon
    return "󰎈"


def set_class(widget, name, on):
    if on:
        widget.add_css_class(name)
    else:
        widget.remove_css_class(name)



class Row:
    """Widgets for one mixer row; `id` keys it in the refresh registry."""

    def __init__(self, panel, rid, icon, label, on_default=None):
        self.id = rid
        self.panel = panel
        self.dragging = False
        self.flush_id = None

        self.box = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=4)
        self.box.add_css_class("row")

        name_wrap = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=0)
        name_wrap.set_size_request(150, -1)
        self.dot = Gtk.Label(label="●")
        self.dot.add_css_class("dot")
        self.icon = Gtk.Label(label=icon)
        self.icon.add_css_class("name")
        self.name = Gtk.Label(label=label, ellipsize=True, xalign=0)
        self.name.set_max_width_chars(20)
        self.name.add_css_class("name")
        name_wrap.append(self.dot)
        name_wrap.append(self.icon)
        name_wrap.append(self.name)

        if on_default:  # device rows: click the name to make default
            click = Gtk.GestureClick()
            click.connect("released", lambda *_a: on_default())
            name_wrap.add_controller(click)
            self.box.append(name_wrap)
        else:
            self.box.append(name_wrap)

        self.scale = Gtk.Scale.new_with_range(Gtk.Orientation.HORIZONTAL,
                                              0, MAX_VOL, 1)
        self.scale.set_draw_value(False)
        self.scale.set_hexpand(True)
        use_step_increment_for_mouse_wheel(self.scale)
        self.scale.connect("value-changed", self._on_value)
        drag = Gtk.GestureDrag()
        drag.connect("drag-begin", lambda *_args: self._grab())
        drag.connect("drag-end", lambda *_args: self._release())
        self.scale.add_controller(drag)
        self.box.append(self.scale)

        self.pct_label = Gtk.Label(xalign=1)
        self.pct_label.add_css_class("pct")
        self.box.append(self.pct_label)

        self.mute_btn = Gtk.ToggleButton(label="󰕾")
        self.mute_btn.add_css_class("mute")
        self.mute_btn.connect("toggled", lambda b: self.panel.write_mute(self))
        self.box.append(self.mute_btn)

    def _grab(self, *a):
        self.dragging = True
        return False

    def _release(self, *a):
        self.dragging = False
        return False

    def _on_value(self, scale):
        self.flush_id or self._schedule_flush()

    def _schedule_flush(self):
        def flush():
            self.flush_id = None
            self.panel.write_volume(self, self.scale.get_value())
        self.flush_id = GLib.timeout_add(90, flush)

    def set_state(self, volume, muted, is_default=False):
        ctx = self.box
        set_class(ctx, "default", is_default)
        set_class(ctx, "muted", muted)
        if not self.dragging and self.flush_id is None:
            self.scale.handler_block_by_func(self._on_value)
            self.scale.set_value(volume)
            self.scale.handler_unblock_by_func(self._on_value)
        self.pct_label.set_text(f"{volume:.0f}%")
        set_class(self.pct_label, "hot", volume > HOT_VOL)
        set_class(self.scale, "hot", volume > HOT_VOL)
        self.mute_btn.set_active(muted)
        self.mute_btn.set_label("󰖁" if muted else "󰕾")


class Panel(Adw.ApplicationWindow):
    def __init__(self, application):
        super().__init__(application=application, title="Sound")
        self.set_decorated(False)
        self.set_default_size(470, -1)
        self.rows = {}      # id -> Row
        add_escape_handler(self)

        card = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=0)
        card.add_css_class("card")

        hdr = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        hdr.add_css_class("hdr")
        title = Gtk.Label(label="󰕾  Sound")
        title.add_css_class("title")
        hdr.append(title)
        focus_dot = Gtk.Label(label="●"); focus_dot.add_css_class("focus-indicator"); focus_dot.set_tooltip_text("Window focused"); hdr.append(focus_dot)
        gear = Gtk.Button(label="󰒓")
        gear.set_tooltip_text("Open pavucontrol")
        gear.add_css_class("gear")
        gear.connect("clicked", lambda *a: subprocess.Popen(
            ["pavucontrol"], start_new_session=True))
        close_btn = Gtk.Button(label="󰅖")
        close_btn.set_tooltip_text("Close")
        close_btn.add_css_class("gear")
        close_btn.connect("clicked", lambda *a: self.close())
        hdr.append(close_btn)
        hdr.append(gear)
        card.append(hdr)
        card.append(Gtk.Separator(orientation=Gtk.Orientation.HORIZONTAL))

        scroll = Gtk.ScrolledWindow()
        scroll.set_policy(Gtk.PolicyType.NEVER, Gtk.PolicyType.NEVER)
        scroll.set_propagate_natural_height(True)
        scroll.set_max_content_height(MAX_CONTENT_HEIGHT)
        body = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=0)
        scroll.set_child(body)

        self.out_sec = self._section(body, "OUTPUT DEVICES")
        self.in_sec = self._section(body, "INPUT DEVICES")
        self.app_sec = self._section(body, "APPLICATIONS")

        card.append(scroll)
        self.set_content(card)
        self.connect("notify::is-active", self._on_active_changed)
        self._on_active_changed(self, None)

    def _on_active_changed(self, window, _pspec):
        set_class(self.get_content(), "focused", window.is_active())

    def _section(self, parent, title):
        holder = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=0)
        holder.rows = {}     # id -> Row (get_children() returns plain
        label = Gtk.Label(label=title, xalign=0)   # widgets, not Row objects)
        label.add_css_class("section")
        holder.append(label)
        self._empty_label(holder)
        parent.append(holder)
        return holder

    def _empty_label(self, holder):
        empty = Gtk.Label(label="nothing playing", xalign=0)
        empty.add_css_class("empty")
        holder.append(empty)
        holder.empty_label = empty

    # ---- state -----------------------------------------------------------

    def refresh(self):
        default_sink = sh("pactl", "get-default-sink")
        default_source = sh("pactl", "get-default-source")
        sinks = [s for s in sh_json("pactl", "-f", "json", "list", "sinks")]
        sources = [s for s in sh_json("pactl", "-f", "json", "list", "sources")
                   if not s.get("name", "").endswith(".monitor")]
        apps = sh_json("pactl", "-f", "json", "list", "sink-inputs")

        self._sync(self.out_sec, [("sink", s["name"]) for s in sinks])
        self._sync(self.in_sec, [("source", s["name"]) for s in sources])
        self._sync(self.app_sec, [("app", a["index"]) for a in apps])

        for s in sinks:
            row = self.rows[("sink", s["name"])]
            row.name.set_text(s.get("description") or s["name"])
            row.set_state(pct(s), is_muted(s), s["name"] == default_sink)
        for s in sources:
            row = self.rows[("source", s["name"])]
            row.name.set_text(s.get("description") or s["name"])
            row.set_state(pct(s), is_muted(s), s["name"] == default_source)
        for a in apps:
            props = a.get("properties", {})
            name = (props.get("application.name")
                    or props.get("media.name") or "Unknown")
            row = self.rows[("app", a["index"])]
            row.name.set_text(name)
            row.icon.set_text(app_icon(name))
            row.set_state(pct(a), is_muted(a))
        return True

    def _sync(self, section, ids):
        """Add/remove rows in `section` until it matches `ids` exactly."""
        if set(section.rows) == set(ids):
            section.empty_label.set_visible(False)
            return
        for rid in list(section.rows):
            if rid not in ids:
                section.remove(section.rows[rid].box)
                del section.rows[rid]
                self.rows.pop(rid, None)
        for rid in ids:
            if rid not in section.rows:
                row = self._build_row(rid)
                section.append(row.box)
                section.rows[rid] = row
                self.rows[rid] = row
        section.empty_label.set_visible(not ids)

    def _build_row(self, rid):
        kind, key = rid
        if kind == "sink":
            return Row(self, rid, "󰓃", "", on_default=lambda:
                       sh("pactl", "set-default-sink", key))
        if kind == "source":
            return Row(self, rid, "󰍬", "", on_default=lambda:
                       sh("pactl", "set-default-source", key))
        return Row(self, rid, "󰎈", "")   # name/icon filled by refresh()

    # ---- writes ----------------------------------------------------------

    def write_volume(self, row, value):
        kind, key = row.id
        if kind == "sink":
            sh("pactl", "set-sink-volume", key, f"{value:.0f}%")
        elif kind == "source":
            sh("pactl", "set-source-volume", key, f"{value:.0f}%")
        else:
            sh("pactl", "set-sink-input-volume", str(key), f"{value:.0f}%")
        row.pct_label.set_text(f"{value:.0f}%")
        set_class(row.pct_label, "hot", value > HOT_VOL)
        set_class(row.scale, "hot", value > HOT_VOL)

    def write_mute(self, row):
        kind, key = row.id
        if kind == "sink":
            sh("pactl", "set-sink-mute", key, "toggle")
        elif kind == "source":
            sh("pactl", "set-source-mute", key, "toggle")
        else:
            sh("pactl", "set-sink-input-mute", str(key), "toggle")
        self.refresh()

    # ---- popup behavior --------------------------------------------------

    def _on_key(self, _w, event):
        if event.keyval == Gdk.KEY_Escape:
            self.close()
        return False


def other_panels():
    """PIDs of running volpanel.py instances that are not us."""
    me = os.getpid()
    pids = []
    for entry in os.listdir("/proc"):
        if not entry.isdigit() or int(entry) == me:
            continue
        try:
            with open(f"/proc/{entry}/cmdline", "rb") as f:
                argv = f.read().decode(errors="replace").split("\0")
        except OSError:
            continue
        if argv and "python" in argv[0] and any(
                a.endswith("volpanel.py") for a in argv[1:]):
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
    app = Adw.Application(application_id="org.hyprland.volpanel", flags=Gio.ApplicationFlags.NON_UNIQUE)

    def activate(application):
        panel = Panel(application)
        panel.present()
        place_window(panel, 470, 300, mode="slot", slot=0)
        GLib.timeout_add(int(POLL * 1000), panel.refresh)
        panel.refresh()

    app.connect("activate", activate)
    app.run(None)


if __name__ == "__main__":
    main()
