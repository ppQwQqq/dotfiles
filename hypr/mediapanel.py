#!/usr/bin/env python3
"""Frosted-glass media control panel for Super+N."""
import base64
import hashlib
import os
import subprocess
import tempfile
import threading
from urllib.parse import unquote, urlparse
from urllib.request import Request, urlopen

from gtk4_panel import (
    Adw,
    Gdk,
    Gio,
    GLib,
    Gtk,
    Pango,
    add_escape_handler,
    install_css,
    place_window,
    setup_prgname,
)

setup_prgname("mediapanel")

POLL = 0.8
SEEK_FLUSH = 90
ART_FILE = "/tmp/mediapanel-art.png"
ART_SIZE = 110
FONT = '"FiraCode Nerd Font Propo", "Noto Sans CJK SC", sans-serif'
PLAYER_ICONS = {"microsoft-edge": "󰊘", "firefox": "󰈹", "mpv": "󰀝"}

CSS = f"""
* {{ font-family: {FONT}; font-size: 13px; outline-width: 0; }}
window, viewport {{ background: transparent; }}
.card {{ background: rgba(22,24,33,.72); border: 1px solid rgba(255,255,255,.09); border-radius: 14px; color: #dfe2ee; transition: border-color 200ms ease, box-shadow 200ms ease; }}
.hdr {{ padding: 12px 10px 6px 16px; }}
.title {{ font-size: 15px; font-weight: 700; color: #c0caf5; }}
.gear {{ background: transparent; border: none; border-radius: 8px; color: #9aa1b5; padding: 2px 6px; font-size: 15px; }}
.gear:hover {{ background: rgba(255,255,255,.10); color: #dfe2ee; }}
separator {{ background: rgba(255,255,255,.07); min-height: 1px; }}
.np {{ padding: 10px 16px 4px; }}
.art-frame {{ border: 1px solid rgba(255,255,255,.12); border-radius: 12px; background: rgba(255,255,255,.05); padding: 4px; }}
.np-title {{ font-size: 16px; font-weight: 700; color: #c0caf5; }}
.np-sub {{ color: #9aa1b5; }}
.chip {{ font-size: 11px; color: #9aa1b5; background: rgba(255,255,255,.05); border-radius: 8px; padding: 3px 8px; }}
.chip.playing {{ color: #7aa2f7; }}
.seek-row {{ padding: 2px 16px; }}
.tlabel {{ color: #9aa1b5; font-size: 11px; min-width: 44px; }}
scale {{ padding: 6px 0; background: transparent; }}
scale trough {{ min-height: 6px; border-radius: 3px; background: rgba(255,255,255,.10); }}
scale highlight {{ border-radius: 3px; background: #7aa2f7; }}
scale slider {{ min-width: 14px; min-height: 14px; margin: -5px -1px; border-radius: 7px; background: #c0caf5; border: 2px solid #161821; }}
scale slider:hover {{ background: #ffffff; }}
.controls {{ padding: 2px 12px 6px; }}
.tb {{ background: rgba(255,255,255,.05); border: 1px solid rgba(255,255,255,.08); border-radius: 12px; color: #dfe2ee; font-size: 17px; padding: 10px 0; }}
.tb:hover {{ background: rgba(255,255,255,.10); color: #c0caf5; }}
.tb.play {{ background: rgba(122,162,247,.20); border-color: rgba(122,162,247,.45); color: #7aa2f7; font-size: 20px; }}
.mode {{ background: rgba(255,255,255,.05); border: 1px solid rgba(255,255,255,.08); border-radius: 10px; color: #9aa1b5; font-size: 12px; padding: 6px 10px; }}
.mode:hover {{ background: rgba(255,255,255,.10); }}
.mode:checked {{ background: rgba(122,162,247,.20); border-color: rgba(122,162,247,.45); color: #7aa2f7; }}
.pills {{ padding: 0 12px 12px; }}
.pill {{ background: rgba(255,255,255,.05); border: 1px solid rgba(255,255,255,.08); border-radius: 8px; color: #9aa1b5; font-size: 11px; padding: 4px 10px; }}
.pill:hover {{ background: rgba(255,255,255,.10); }}
.pill:checked {{ background: rgba(122,162,247,.20); border-color: rgba(122,162,247,.45); color: #7aa2f7; }}
.empty {{ padding: 34px 20px; }}
.empty-ico {{ font-size: 30px; color: #565f89; }}
.empty-txt {{ color: #9aa1b5; }}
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


def set_class(widget, name, on):
    if on:
        widget.add_css_class(name)
    else:
        widget.remove_css_class(name)


def fmt_time(sec):
    sec = max(0, int(sec))
    hours, rem = divmod(sec, 3600)
    minutes, seconds = divmod(rem, 60)
    return f"{hours}:{minutes:02d}:{seconds:02d}" if hours else f"{minutes}:{seconds:02d}"


def ctl(*args, target=None):
    cmd = ["playerctl"]
    if target:
        cmd += ["--player", target]
    cmd += list(args)
    return sh(*cmd)


def fetch_state(target=None):
    status = ctl("status", target=target)
    title = ctl("metadata", "xesam:title", target=target)
    if not status and not title:
        return None
    state = {"status": status or "Paused", "title": title}
    for key in ("xesam:artist", "xesam:album", "mpris:length", "mpris:artUrl"):
        state[key] = ctl("metadata", key, target=target)
    state["player"] = target or ctl("metadata", "--format", "{{playerName}}", target=target)
    try:
        state["length"] = int(state["mpris:length"]) / 1e6
    except (ValueError, TypeError):
        state["length"] = 0.0
    try:
        state["pos"] = float(ctl("position", target=target))
    except (ValueError, TypeError):
        state["pos"] = 0.0
    state["loop"] = ctl("loop", target=target) or "None"
    state["shuffle"] = ctl("shuffle", target=target) == "On"
    return state


def player_list():
    seen, players = set(), []
    for name in sh("playerctl", "-l").splitlines():
        if name and name not in seen:
            seen.add(name)
            players.append(name)
    return players


class Panel(Adw.ApplicationWindow):
    def __init__(self, application):
        super().__init__(application=application, title="Media")
        self.set_decorated(False)
        self.set_default_size(470, -1)
        self.target = None
        self.selected_player = None
        self.seek_dragging = False
        self.seek_flush = None
        self.cur_art_url = None
        self.art_generation = 0
        self.pill_names = []
        add_escape_handler(self)

        card = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=0)
        card.add_css_class("card")
        header = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=4)
        header.add_css_class("hdr")
        title = Gtk.Label(label="󰒯  Media", xalign=0)
        title.add_css_class("title")
        title.set_hexpand(True)
        header.append(title)
        focus_dot = Gtk.Label(label="●"); focus_dot.add_css_class("focus-indicator"); focus_dot.set_tooltip_text("Window focused"); header.append(focus_dot)
        close = Gtk.Button(label="󰅖")
        close.add_css_class("gear")
        close.set_tooltip_text("Close")
        close.connect("clicked", lambda *_: self.close())
        header.append(close)
        card.append(header)
        card.append(Gtk.Separator(orientation=Gtk.Orientation.HORIZONTAL))

        self.empty = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=10)
        self.empty.add_css_class("empty")
        icon = Gtk.Label(label="󰎈")
        icon.add_css_class("empty-ico")
        text = Gtk.Label(label="No player running\nOpen any video or music and it appears here")
        text.add_css_class("empty-txt")
        self.empty.append(icon)
        self.empty.append(text)
        card.append(self.empty)

        self.content = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=0)
        now_playing = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=14)
        now_playing.add_css_class("np")
        self.art = Gtk.Picture()
        self.art.set_content_fit(Gtk.ContentFit.COVER)
        self.art.set_size_request(ART_SIZE, ART_SIZE)
        self.art.set_paintable(None)
        art_frame = Gtk.Box()
        art_frame.add_css_class("art-frame")
        art_frame.set_size_request(ART_SIZE + 10, ART_SIZE + 10)
        art_frame.append(self.art)
        now_playing.append(art_frame)

        info = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=6)
        self.np_title = Gtk.Label(label="—", xalign=0)
        self.np_title.add_css_class("np-title")
        self.np_title.set_ellipsize(Pango.EllipsizeMode.END)
        self.np_title.set_wrap(True)
        self.np_title.set_lines(2)
        info.append(self.np_title)
        self.np_sub = Gtk.Label(label="", xalign=0)
        self.np_sub.add_css_class("np-sub")
        self.np_sub.set_ellipsize(Pango.EllipsizeMode.END)
        info.append(self.np_sub)
        self.chip = Gtk.Label(label="", xalign=0)
        self.chip.add_css_class("chip")
        self.chip.set_halign(Gtk.Align.START)
        info.append(self.chip)
        now_playing.append(info)
        self.content.append(now_playing)

        seek_row = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        seek_row.add_css_class("seek-row")
        self.pos_lbl = Gtk.Label(label="0:00", xalign=0)
        self.pos_lbl.add_css_class("tlabel")
        seek_row.append(self.pos_lbl)
        self.seek = Gtk.Scale.new_with_range(Gtk.Orientation.HORIZONTAL, 0, 1, 1)
        self.seek.set_draw_value(False)
        self.seek.set_hexpand(True)
        self.seek.connect("value-changed", self._on_seek)
        drag = Gtk.GestureDrag()
        drag.connect("drag-begin", lambda *_: self._grab_seek())
        drag.connect("drag-end", lambda *_: self._release_seek())
        self.seek.add_controller(drag)
        seek_row.append(self.seek)
        self.len_lbl = Gtk.Label(label="0:00", xalign=1)
        self.len_lbl.add_css_class("tlabel")
        seek_row.append(self.len_lbl)
        self.content.append(seek_row)

        transport = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8, homogeneous=True)
        transport.add_css_class("controls")
        for glyph, command in (("󰒮", "previous"), ("󰒭", "next")):
            button = Gtk.Button(label=glyph)
            button.add_css_class("tb")
            button.connect("clicked", lambda *_a, c=command: self._ctl(c))
            transport.append(button)
        self.play_btn = Gtk.Button(label="󰐊")
        self.play_btn.add_css_class("tb")
        self.play_btn.add_css_class("play")
        self.play_btn.connect("clicked", lambda *_: self._ctl("play-pause"))
        transport.insert_child_after(self.play_btn, transport.get_first_child())
        self.content.append(transport)

        modes = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        modes.add_css_class("controls")
        self.loop_btn = Gtk.ToggleButton(label="󰕘  off")
        self.loop_btn.add_css_class("mode")
        self.loop_btn.set_hexpand(True)
        self.loop_btn.connect("toggled", self._on_loop)
        modes.append(self.loop_btn)
        self.shuf_btn = Gtk.ToggleButton(label="󰒝  off")
        self.shuf_btn.add_css_class("mode")
        self.shuf_btn.set_hexpand(True)
        self.shuf_btn.connect("toggled", self._on_shuf)
        modes.append(self.shuf_btn)
        self.content.append(modes)

        self.pill_box = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=6)
        self.pill_box.add_css_class("pills")
        self.content.append(self.pill_box)
        card.append(self.content)
        self.set_content(card)
        self.connect("notify::is-active", self._on_active_changed)
        self._on_active_changed(self, None)

    def _on_active_changed(self, window, _pspec):
        set_class(self.get_content(), "focused", window.is_active())

    def _children(self, widget):
        child = widget.get_first_child()
        while child:
            next_child = child.get_next_sibling()
            yield child
            child = next_child

    def _ctl(self, *args):
        ctl(*args, target=self.target)
        self.refresh()

    def refresh(self):
        names = player_list()
        states = {}
        for name in names:
            state = fetch_state(target=name)
            if state is not None:
                states[name] = state
        names = [name for name in names if name in states]

        if names != self.pill_names:
            for child in list(self._children(self.pill_box)):
                self.pill_box.remove(child)
            self.pill_names = names
            for name in names:
                button = Gtk.ToggleButton(label=name)
                button.add_css_class("pill")
                handler = lambda btn, _name=name: self._pick(btn, _name)
                button._pick_handler = handler
                button.connect("toggled", handler)
                self.pill_box.append(button)

        if not names:
            self.target = None
            self.selected_player = None
            self._update_art("")
            self.empty.set_visible(True)
            self.content.set_visible(False)
            return True

        if self.target not in names:
            playing = [name for name in names if states[name]["status"] == "Playing"]
            self.target = playing[0] if playing else names[0]
        self.selected_player = states[self.target]
        state = self.selected_player

        self.empty.set_visible(False)
        self.content.set_visible(True)

        for button in self._children(self.pill_box):
            button.handler_block_by_func(button._pick_handler)
            button.set_active(button.get_label() == self.target)
            button.handler_unblock_by_func(button._pick_handler)

        self.np_title.set_text(state["title"] or "Unknown")
        self.np_sub.set_text(" · ".join(x for x in (state["xesam:artist"], state["xesam:album"]) if x))
        playing = state["status"] == "Playing"
        player = self.target
        self.chip.set_text(f"{PLAYER_ICONS.get(player, '󰎈')}  {player}  ·  {'▶  Playing' if playing else '⏸  Paused'}")
        set_class(self.chip, "playing", playing)
        self.play_btn.set_label("󰏤" if playing else "󰐊")

        self._update_art(state["mpris:artUrl"])
        length, pos = state["length"], state["pos"]
        self.len_lbl.set_text(fmt_time(length))
        if not self.seek_dragging:
            self.seek.handler_block_by_func(self._on_seek)
            self.seek.set_range(0, max(1, int(length)))
            self.seek.set_value(min(pos, length))
            self.seek.handler_unblock_by_func(self._on_seek)
            self.pos_lbl.set_text(fmt_time(pos))

        self.loop_btn.handler_block_by_func(self._on_loop)
        self.loop_btn.set_active(state["loop"] != "None")
        self.loop_btn.handler_unblock_by_func(self._on_loop)
        self.loop_btn.set_label(f"󰕘  {state['loop'].lower()}")
        self.shuf_btn.handler_block_by_func(self._on_shuf)
        self.shuf_btn.set_active(state["shuffle"])
        self.shuf_btn.handler_unblock_by_func(self._on_shuf)
        self.shuf_btn.set_label(f"󰒝  {'on' if state['shuffle'] else 'off'}")
        return True

    def _set_art_file(self, filename):
        try:
            self.art.set_paintable(Gdk.Texture.new_from_filename(filename))
        except Exception:
            self.art.set_paintable(None)

    def _download_art(self, url, generation):
        filename = os.path.join(
            tempfile.gettempdir(),
            "mediapanel-art-" + hashlib.sha256(url.encode()).hexdigest() + ".img")
        temporary = filename + ".part"
        try:
            request = Request(url, headers={"User-Agent": "mediapanel/1.0"})
            with urlopen(request, timeout=4) as response, open(temporary, "wb") as handle:
                remaining = 8 * 1024 * 1024
                while remaining:
                    chunk = response.read(min(65536, remaining))
                    if not chunk:
                        break
                    handle.write(chunk)
                    remaining -= len(chunk)
                if response.read(1):
                    raise ValueError("artwork exceeds size limit")
            os.replace(temporary, filename)
        except Exception:
            try:
                os.unlink(temporary)
            except OSError:
                pass
            filename = None

        def apply():
            if generation == self.art_generation:
                if filename:
                    self._set_art_file(filename)
                else:
                    self.art.set_paintable(None)
            return False

        GLib.idle_add(apply)

    def _update_art(self, url):
        if url == self.cur_art_url:
            return
        self.cur_art_url = url
        self.art_generation += 1
        generation = self.art_generation
        self.art.set_paintable(None)
        if not url:
            return
        try:
            if url.startswith("data:image"):
                data = base64.b64decode(url.split(",", 1)[1] + "===")
                with open(ART_FILE, "wb") as handle:
                    handle.write(data)
                self._set_art_file(ART_FILE)
            elif url.startswith("file://"):
                self._set_art_file(unquote(urlparse(url).path))
            elif url.startswith(("https://", "http://")):
                threading.Thread(target=self._download_art, args=(url, generation), daemon=True).start()
        except Exception:
            self.art.set_paintable(None)

    def _pick(self, button, name):
        if button.get_active():
            self.target = name
        else:
            button.handler_block_by_func(button._pick_handler)
            button.set_active(True)
            button.handler_unblock_by_func(button._pick_handler)
        self.refresh()

    def _on_loop(self, *_):
        ctl("loop", "toggle", target=self.target)
        self.refresh()

    def _on_shuf(self, *_):
        ctl("shuffle", "toggle", target=self.target)
        self.refresh()

    def _grab_seek(self):
        self.seek_dragging = True

    def _release_seek(self):
        self.seek_dragging = False

    def _on_seek(self, scale):
        self.pos_lbl.set_text(fmt_time(scale.get_value()))
        if self.seek_flush:
            return
        def flush():
            self.seek_flush = None
            ctl("position", f"{self.seek.get_value():.2f}", target=self.target)
            return False
        self.seek_flush = GLib.timeout_add(SEEK_FLUSH, flush)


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
        if argv and "python" in argv[0] and any(arg.endswith("mediapanel.py") for arg in argv[1:]):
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
    app = Adw.Application(application_id="org.hyprland.mediapanel", flags=Gio.ApplicationFlags.NON_UNIQUE)
    def activate(application):
        panel = Panel(application)
        panel.present()
        place_window(panel, 470, 300, mode="under-bar")
        GLib.timeout_add(int(POLL * 1000), panel.refresh)
        panel.refresh()
    app.connect("activate", activate)
    app.run(None)


if __name__ == "__main__":
    main()
