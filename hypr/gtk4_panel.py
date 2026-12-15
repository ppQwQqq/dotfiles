#!/usr/bin/env python3
"""Shared GTK4/libadwaita helpers for the Hyprland frosted panels."""
import json
import os
import subprocess

import gi

gi.require_version("Gtk", "4.0")
gi.require_version("Adw", "1")
from gi.repository import Adw, Gdk, Gio, GLib, Gtk, Pango


def setup_prgname(name):
    """Set the Wayland app_id before the application/window is realized."""
    GLib.set_prgname(name)


def install_css(css):
    """Install application CSS on the current display."""
    provider = Gtk.CssProvider()
    provider.load_from_data(css.encode())
    display = Gdk.Display.get_default()
    if display:
        Gtk.StyleContext.add_provider_for_display(
            display, provider, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION)
    return provider


def add_escape_handler(window):
    """Close a panel when Escape is pressed."""
    controller = Gtk.EventControllerKey()

    def on_key(_controller, keyval, _keycode, _state):
        if keyval == Gdk.KEY_Escape:
            window.close()
            return True
        return False

    controller.connect("key-pressed", on_key)
    window.add_controller(controller)
    return controller


def use_step_increment_for_mouse_wheel(scale):
    """Use the slider's step increment for wheel scrolls."""
    controller = Gtk.EventControllerScroll.new(Gtk.EventControllerScrollFlags.VERTICAL)
    controller.set_propagation_phase(Gtk.PropagationPhase.CAPTURE)

    def on_scroll(controller, _dx, dy):
        if controller.get_unit() != Gdk.ScrollUnit.WHEEL or dy == 0:
            return False
        scale = controller.get_widget()
        step = scale.get_adjustment().get_step_increment()
        scale.set_value(scale.get_value() - dy * step)
        return True

    controller.connect("scroll", on_scroll)
    scale.add_controller(controller)


def hyprctl(*args, timeout=3):
    signature = os.environ.get("HYPRLAND_INSTANCE_SIGNATURE")
    command = ["hyprctl"]
    if signature:
        command.extend(["-i", signature])
    command.extend(args)
    try:
        return subprocess.run(command, capture_output=True, text=True,
                              timeout=timeout).stdout.strip()
    except Exception:
        return ""


def place_window(window, width, height, mode="center", retries=10, slot=None,
                right_offset=None):
    """Move a mapped panel using the existing Hyprland Lua dispatch method."""
    if not os.environ.get("HYPRLAND_INSTANCE_SIGNATURE"):
        return

    def attempt(remaining):
        try:
            monitors = json.loads(hyprctl("monitors", "-j"))
            clients = json.loads(hyprctl("clients", "-j"))
            monitor = next((item for item in monitors if item.get("focused")), None)
            client = next((item for item in clients if item.get("pid") == os.getpid()), None)
            if monitor and client:
                # monitors -j reports physical pixels; window at/size are
                # logical, so scale the monitor box down before doing any
                # centering math (fractional scales included).
                mscale = monitor.get("scale") or 1
                mon_w = monitor["width"] / mscale
                mon_h = monitor["height"] / mscale
                actual_w, actual_h = client.get("size", [width, height])
                if mode == "center":
                    x = monitor["x"] + int((mon_w - actual_w) // 2)
                    y = monitor["y"] + int((mon_h - actual_h) // 2)
                elif mode == "under-bar":
                    x = monitor["x"] + int((mon_w - actual_w) // 2)
                    y = monitor["y"] + 46
                elif right_offset is not None:
                    x = monitor["x"] + int(mon_w) - actual_w - right_offset
                    y = monitor["y"] + 50
                elif slot is not None:
                    gap = 10
                    x = monitor["x"] + int(mon_w) - actual_w - gap - slot * (actual_w + gap)
                    y = monitor["y"] + 46
                else:
                    return False
                lua = (f'hl.dsp.window.move({{ window = "address:{client["address"]}", '
                       f'x = {x}, y = {y} }})')
                hyprctl("dispatch", lua)
            elif remaining:
                GLib.timeout_add(150, attempt, remaining - 1)
        except Exception:
            if remaining:
                GLib.timeout_add(150, attempt, remaining - 1)
        return False

    GLib.timeout_add(150, attempt, retries)


class PanelApplication(Adw.Application):
    """Small application wrapper for one-window standalone panel scripts."""

    def __init__(self, app_id, activate):
        super().__init__(application_id=app_id,
                         flags=Gio.ApplicationFlags.NON_UNIQUE)
        self._activate = activate

    def do_activate(self):
        self._activate(self)


def run_panel(app_id, activate, css=None):
    setup_prgname(app_id.rsplit(".", 1)[-1])
    if css:
        install_css(css)
    app = PanelApplication(app_id, activate)
    return app.run(None)


def label(text="", css=None, **kwargs):
    widget = Gtk.Label(label=text, **kwargs)
    if css:
        widget.add_css_class(css)
    return widget


def box(orientation=Gtk.Orientation.VERTICAL, spacing=0, css=None):
    widget = Gtk.Box(orientation=orientation, spacing=spacing)
    if css:
        widget.add_css_class(css)
    return widget
