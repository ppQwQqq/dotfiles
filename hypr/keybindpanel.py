#!/usr/bin/env python3
"""GTK4/libadwaita viewer for the current Hyprland Super shortcuts."""
import os

from gtk4_panel import Adw, Gio, Gdk, Gtk, Pango, add_escape_handler, install_css, place_window, setup_prgname

setup_prgname("keybindpanel")

FONT = '"FiraCode Nerd Font Propo", "Noto Sans CJK SC", sans-serif'

SHORTCUTS = [
    ("LAUNCHERS", [
        ("󰆍  Super + Enter", "Open terminal"),
        ("󰘳  Super + /", "Open this shortcut panel"),
        ("󰍉  Super + D", "Application launcher"),
        ("󰉋  Super + E", "File manager"),
        ("󰹑  Super + Shift + S", "Screenshot and copy"),
    ]),
    ("WINDOWS", [
        ("󰅖  Super + Q", "Close focused window"),
        ("󰗧  Super + Shift + E", "Exit Hyprland"),
        ("󰖲  Super + F", "Toggle fullscreen"),
        ("󰕰  Super + V", "Toggle floating"),
        ("󰍂  Super + M", "Minimize to special workspace"),
        ("󰍂  Super + Shift + M", "Toggle minimized workspace"),
        ("󰘳  Super + P", "Toggle pseudo-tile"),
        ("󰅀  Super + Tab", "Window switcher"),
    ]),
    ("PANELS", [
        ("󰢻  Super + C", "Control center"),
        ("󰐊  Super + N", "Media panel"),
        ("󰏖  Super + Y", "Package viewer"),
        ("󰒓  Super + R", "Resource monitor"),
        ("󰒓  Super + B", "System tray panel"),
    ]),
    ("WORKSPACES", [
        ("Super + 1–3", "Focus workspace 1–3"),
        ("Super + Shift + 1–3", "Move window to workspace 1–3"),
        ("Super + Mouse wheel", "Cycle workspaces"),
    ]),
    ("WINDOW NAVIGATION", [
        ("Super + H / J / K / L", "Focus left / down / up / right"),
        ("Super + Shift + H / J / K / L", "Move window left / down / up / right"),
        ("Super + Arrow keys", "Move focused window; repeats while held"),
        ("Super + Ctrl + Arrow keys", "Resize floating window; repeats while held"),
    ]),
    ("GROUPS AND LAYOUT", [
        ("Super + G", "Toggle window group"),
        ("Super + [ / ]", "Previous / next group"),
        ("Super + Alt + H / J / K / L", "Move into directional group"),
        ("Super + Alt + O", "Move window out of group"),
        ("Super + T", "Master layout"),
        ("Super + Shift + T", "Dwindle layout"),
    ]),
    ("MOUSE", [
        ("Super + mouse_down / mouse_up", "Cycle workspaces"),
        ("Super + mouse:272", "Move window"),
        ("Super + mouse:273", "Resize window"),
    ]),
    ("MEDIA", [
        ("Super + ,", "Previous track"),
        ("Super + .", "Play / Pause"),
        ("Super + ;", "Next track"),
    ]),
    ("VOLUME", [
        ("Super + =", "Volume up 5%"),
        ("Super + -", "Volume down 5%"),
        ("Super + 0", "Toggle mute"),
    ]),
    ("SCREEN BRIGHTNESS", [
        ("Super + Ctrl + = / -", "Raise / lower backlight by 5%"),
        ("Brightness up / down keys", "Same controls, hold to repeat"),
    ]),
]

CSS = f"""
* {{ font-family: {FONT}; font-size: 13px; outline-width: 0; }}
window, viewport, scrolledwindow {{ background: transparent; }}
.card {{ background: rgba(22,24,33,.94); border: 1px solid rgba(139,233,253,.20); border-radius: 16px; color: #dfe2ee; transition: border-color 200ms ease, box-shadow 200ms ease; }}
.header {{ padding: 14px 14px 10px 18px; }}
.title {{ font-size: 17px; font-weight: 700; color: #c0caf5; }}
.subtitle {{ font-size: 11px; color: #9aa1b5; padding: 0 18px 12px; }}
.close {{ background: transparent; border: none; border-radius: 8px; color: #9aa1b5; padding: 3px 7px; font-size: 15px; }}
.close:hover {{ background: rgba(255,255,255,.10); color: #dfe2ee; }}
.section {{ color: #8be9fd; font-size: 11px; font-weight: 700; padding: 12px 18px 5px; }}
.rows {{ padding: 0 12px 4px; }}
.row {{ background: rgba(255,255,255,.045); border: 1px solid rgba(255,255,255,.07); border-radius: 9px; padding: 7px 10px; margin: 2px 0; }}
.row:hover {{ background: rgba(139,233,253,.11); border-color: rgba(139,233,253,.25); }}
.binding {{ color: #f8f8f2; font-weight: 600; }}
.action {{ color: #9aa1b5; }}
separator {{ background: rgba(255,255,255,.08); min-height: 1px; }}
scrollbar slider {{ background: rgba(139,233,253,.35); border-radius: 6px; min-width: 7px; }}
.card.focused {{ border-color: rgba(122,162,247,.50); box-shadow: 0 0 12px 2px rgba(122,162,247,.18); }}
.card.light.focused {{ border-color: rgba(122,162,247,.50); box-shadow: 0 0 12px 2px rgba(122,162,247,.15); }}
.focus-indicator {{ font-size: 9px; color: #7aa2f7; padding: 0 4px; opacity: 0; transition: opacity 200ms ease; }}
.focused .focus-indicator {{ opacity: 1; }}
"""


def set_class(widget, name, on):
    if on:
        widget.add_css_class(name)
    else:
        widget.remove_css_class(name)


def build_row(binding, action):
    row = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=12)
    row.add_css_class("row")
    key = Gtk.Label(label=binding, xalign=0)
    key.add_css_class("binding")
    key.set_width_chars(31)
    key.set_ellipsize(Pango.EllipsizeMode.END)
    desc = Gtk.Label(label=action, xalign=0)
    desc.add_css_class("action")
    desc.set_hexpand(True)
    desc.set_ellipsize(Pango.EllipsizeMode.END)
    row.append(key)
    row.append(desc)
    return row


class Panel(Adw.ApplicationWindow):
    def __init__(self, app):
        super().__init__(application=app, title="Super Shortcuts")
        self.set_decorated(False)
        self.set_default_size(620, 760)
        add_escape_handler(self)

        card = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
        card.add_css_class("card")
        header = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=6)
        header.add_css_class("header")
        title = Gtk.Label(label="󰌌  Super Shortcuts", xalign=0)
        title.add_css_class("title")
        title.set_hexpand(True)
        close = Gtk.Button(label="󰅖")
        close.add_css_class("close")
        close.set_tooltip_text("Close")
        close.connect("clicked", lambda *_: self.close())
        header.append(title)
        focus_dot = Gtk.Label(label="●"); focus_dot.add_css_class("focus-indicator"); focus_dot.set_tooltip_text("Window focused"); header.append(focus_dot)
        header.append(close)
        card.append(header)
        card.append(Gtk.Label(label="Current Hyprland keybindings · Super is the Windows/Meta key", xalign=0))
        card.get_last_child().add_css_class("subtitle")
        card.append(Gtk.Separator(orientation=Gtk.Orientation.HORIZONTAL))

        scroll = Gtk.ScrolledWindow()
        scroll.set_vexpand(True)
        scroll.set_policy(Gtk.PolicyType.NEVER, Gtk.PolicyType.AUTOMATIC)
        body = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
        for section, entries in SHORTCUTS:
            heading = Gtk.Label(label=section, xalign=0)
            heading.add_css_class("section")
            body.append(heading)
            rows = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
            rows.add_css_class("rows")
            for binding, action in entries:
                rows.append(build_row(binding, action))
            body.append(rows)
        scroll.set_child(body)
        card.append(scroll)
        self.set_content(card)
        self.connect("notify::is-active", self._on_active_changed)
        self._on_active_changed(self, None)

    def _on_active_changed(self, window, _pspec):
        set_class(self.get_content(), "focused", window.is_active())


def activate(app):
    window = Panel(app)
    window.present()
    place_window(window, 620, 760, mode="center")


def other_instances():
    me = os.getpid()
    matches = []
    for entry in os.listdir("/proc"):
        if not entry.isdigit() or int(entry) == me:
            continue
        try:
            argv = open(
                f"/proc/{entry}/cmdline",
                "rb",
            ).read().decode(errors="replace").split("\0")
        except OSError:
            continue
        if argv and "python" in argv[0] and any(
            arg.endswith("keybindpanel.py") for arg in argv[1:]
        ):
            matches.append(int(entry))
    return matches


def main():
    if other_instances():
        for pid in other_instances():
            try:
                os.kill(pid, 15)
            except OSError:
                pass
        return 0
    setup_prgname("keybindpanel")
    app = Adw.Application(
        application_id="org.hyprland.SuperShortcuts",
        flags=Gio.ApplicationFlags.NON_UNIQUE,
    )
    app.connect("activate", activate)
    install_css(CSS)
    return app.run(None)


if __name__ == "__main__":
    raise SystemExit(main())
