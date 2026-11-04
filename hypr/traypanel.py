#!/usr/bin/env python3
"""
System tray panel — shows all registered StatusNotifierItem icons in a
compact GTK3 popup.  Toggled with Super+T (see hyprland.lua).
"""

import sys
import struct
import subprocess
from pathlib import Path

import gi
gi.require_version("Gtk", "3.0")
gi.require_version("GdkPixbuf", "2.0")
from gi.repository import Gtk, GdkPixbuf, GLib, Gio, Gdk

# ── D-Bus SNI constants ────────────────────────────────────────────────────
SNI_IFACE = "org.kde.StatusNotifierItem"
SNI_WATCHER = "org.kde.StatusNotifierWatcher"
SNI_PATH = "/StatusNotifierWatcher"
PROPS_IFACE = "org.freedesktop.DBus.Properties"

# Where sni-proxy saves pixmap icons
ICON_DIR = Path.home() / ".local" / "share" / "icons" / "hicolor" / "48x48" / "apps"
MAPPING_PATH = Path.home() / ".config" / "quickshell" / "hyprbar" / "sni-icons.json"

# ── helpers ─────────────────────────────────────────────────────────────────

def get_bus():
    return Gio.bus_get_sync(Gio.BusType.SESSION, None)


def get_registered_items(conn):
    """Return list of SNI item IDs from the watcher."""
    try:
        result = conn.call_sync(
            SNI_WATCHER, SNI_PATH,
            PROPS_IFACE, "Get",
            GLib.Variant("(ss)", (SNI_WATCHER, "RegisteredStatusNotifierItems")),
            GLib.VariantType("(v)"),
            Gio.DBusCallFlags.NONE, 1000, None,
        )
        val = result.get_child_value(0).get_variant()
        return [val.get_child_value(i).get_string() for i in range(val.n_children())]
    except Exception as e:
        print(f"watcher error: {e}", file=sys.stderr)
        return []


def get_sni_properties(conn, bus_name, path):
    """Fetch all SNI properties for one item."""
    try:
        result = conn.call_sync(
            bus_name, path,
            PROPS_IFACE, "GetAll",
            GLib.Variant("(s)", (SNI_IFACE,)),
            GLib.VariantType("(a{sv})"),
            Gio.DBusCallFlags.NONE, 2000, None,
        )
        dict_val = result.get_child_value(0)
        props = {}
        for i in range(dict_val.n_children()):
            entry = dict_val.get_child_value(i)
            key = entry.get_child_value(0).get_string()
            props[key] = entry.get_child_value(1).get_variant()
        return props
    except Exception as e:
        print(f"  props error for {bus_name}{path}: {e}", file=sys.stderr)
        return None


def variant_string(var, default=""):
    try:
        return var.get_string() if var else default
    except Exception:
        return default


def load_icon_mapping():
    """Load the sni-proxy pixmap→PNG mapping."""
    import json
    try:
        return json.loads(MAPPING_PATH.read_text())
    except Exception:
        return {}


def argb_to_rgba(argb_bytes):
    if len(argb_bytes) % 4 != 0:
        return None
    rgba = bytearray(len(argb_bytes))
    for i in range(0, len(argb_bytes), 4):
        a, r, g, b = argb_bytes[i], argb_bytes[i+1], argb_bytes[i+2], argb_bytes[i+3]
        rgba[i], rgba[i+1], rgba[i+2], rgba[i+3] = r, g, b, a
    return bytes(rgba)


def pixmap_to_pixbuf(width, height, argb_data):
    """Convert raw ARGB pixmap to GdkPixbuf."""
    rgba = argb_to_rgba(argb_data)
    if not rgba:
        return None
    try:
        return GdkPixbuf.Pixbuf.new_from_data(
            rgba, GdkPixbuf.Colorspace.RGB, True, 8,
            width, height, width * 4,
        )
    except Exception:
        return None


def extract_largest_pixmap(props):
    """Get the largest pixmap from IconPixmap property."""
    pixmap_prop = props.get("IconPixmap")
    if not pixmap_prop:
        return None, None, None
    try:
        best_w, best_h, best_data = 0, 0, None
        for i in range(pixmap_prop.n_children()):
            entry = pixmap_prop.get_child_value(i)
            w = entry.get_child_value(0).get_int32()
            h = entry.get_child_value(1).get_int32()
            data = entry.get_child_value(2)
            raw = bytes([data.get_child_value(j).get_byte() for j in range(data.n_children())])
            if w * h > best_w * best_h:
                best_w, best_h, best_data = w, h, raw
        return best_w, best_h, best_data
    except Exception:
        return None, None, None


def load_icon_pixbuf(props, sni_id, icon_mapping):
    """Try every known method to get a GdkPixbuf for this tray item."""
    icon_name = variant_string(props.get("IconName"))
    icon_pixmap_path = variant_string(props.get("IconPixmapPath"))
    icon_theme_path = variant_string(props.get("IconThemePath"))

    # 1) If we have a saved PNG from sni-proxy, use it
    if sni_id in icon_mapping:
        path = icon_mapping[sni_id]
        try:
            return GdkPixbuf.Pixbuf.new_from_file_at_size(path, 24, 24)
        except Exception:
            pass

    # 2) If IconName is set, try GTK icon theme
    if icon_name:
        theme = Gtk.IconTheme.get_default()
        if icon_theme_path:
            theme.prepend_search_path(icon_theme_path)
        for size in (24, 22, 20, 18, 16, 32, 48):
            try:
                pixbuf = theme.load_icon(icon_name, size, Gtk.IconLookupFlags.FORCE_SIZE)
                if pixbuf:
                    return pixbuf
            except Exception:
                continue
        # Try loading as a file path
        for ext in ("", ".png", ".svg"):
            candidate = Path(icon_name + ext) if not ext else Path(icon_name)
            if candidate.exists():
                try:
                    return GdkPixbuf.Pixbuf.new_from_file_at_size(str(candidate), 24, 24)
                except Exception:
                    pass
        if icon_theme_path:
            for ext in (".png", ".svg", ""):
                candidate = Path(icon_theme_path) / (icon_name + ext)
                if candidate.exists():
                    try:
                        return GdkPixbuf.Pixbuf.new_from_file_at_size(str(candidate), 24, 24)
                    except Exception:
                        pass

    # 3) Try IconPixmap (raw ARGB data)
    w, h, data = extract_largest_pixmap(props)
    if data:
        pb = pixmap_to_pixbuf(w, h, data)
        if pb:
            return pb.scale_simple(24, 24, GdkPixbuf.InterpType.BILINEAR)

    # 4) IconPixmapPath (file path)
    if icon_pixmap_path:
        try:
            return GdkPixbuf.Pixbuf.new_from_file_at_size(icon_pixmap_path, 24, 24)
        except Exception:
            pass

    return None


# ── Panel ───────────────────────────────────────────────────────────────────

class TrayPanel(Gtk.Window):
    def __init__(self):
        super().__init__(type=Gtk.WindowType.TOPLEVEL)
        self.set_title("System Tray")
        self.set_type_hint(Gdk.WindowTypeHint.DOCK)
        self.set_skip_taskbar_hint(True)
        self.set_skip_pager_hint(True)
        self.set_decorated(False)
        self.set_keep_above(True)
        self.set_resizable(False)
        self.stick()

        # Dark theme
        css = Gtk.CssProvider()
        css.load_from_data(b"""
            window {
                background-color: #1a1b26;
                border: 1px solid rgba(78, 93, 120, 0.2);
                border-radius: 14px;
            }
            .tray-item {
                background-color: rgba(22, 27, 42, 0.6);
                border: 1px solid rgba(78, 93, 120, 0.25);
                border-radius: 10px;
                padding: 8px 6px;
                min-width: 100px;
                min-height: 72px;
            }
            .tray-item:hover {
                background-color: rgba(139, 233, 253, 0.08);
                border-color: rgba(139, 233, 253, 0.45);
            }
            .title-label {
                color: #d8b4fe;
                font-size: 13px;
                font-weight: bold;
            }
            .icon-label {
                color: #9aa1b5;
                font-size: 11px;
            }
            .empty-label {
                color: #667085;
                font-size: 12px;
            }
        """)
        Gtk.StyleContext.add_provider_for_screen(
            Gdk.Screen.get_default(), css, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION
        )

        self.set_border_width(10)
        self._build_ui()
        self._load_items()

    def _build_ui(self):
        vbox = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=8)
        self.add(vbox)

        title = Gtk.Label(label=" 󰒓  System Tray")
        title.get_style_context().add_class("title-label")
        title.set_xalign(0)
        vbox.pack_start(title, False, False, 0)

        sep = Gtk.Separator(orientation=Gtk.Orientation.HORIZONTAL)
        vbox.pack_start(sep, False, False, 0)

        self.item_box = Gtk.FlowBox()
        self.item_box.set_max_children_per_line(3)
        self.item_box.set_min_children_per_line(3)
        self.item_box.set_selection_mode(Gtk.SelectionMode.NONE)
        self.item_box.set_column_spacing(8)
        self.item_box.set_row_spacing(8)
        self.item_box.set_homogeneous(True)
        vbox.pack_start(self.item_box, False, False, 0)

        self.status_label = Gtk.Label(label="")
        self.status_label.get_style_context().add_class("icon-label")
        self.status_label.set_xalign(0)
        vbox.pack_start(self.status_label, False, False, 0)

    def _load_items(self):
        conn = get_bus()
        items = get_registered_items(conn)
        icon_mapping = load_icon_mapping()

        self.status_label.set_text(f"Found {len(items)} SNI items")

        if not items:
            label = Gtk.Label(label="No tray items registered")
            label.get_style_context().add_class("empty-label")
            self.item_box.add(label)
            return

        for item_id in items:
            bus_name, sep, path = item_id.partition("/")
            if not sep:
                bus_name, path = item_id, "/StatusNotifierItem"
            else:
                path = "/" + path

            props = get_sni_properties(conn, bus_name, path)
            if not props:
                continue

            sni_id = variant_string(props.get("Id"), item_id)
            title = variant_string(props.get("Title"), sni_id)
            tooltip_title = variant_string(props.get("tooltipTitle"), "")
            tooltip_desc = variant_string(props.get("tooltipDescription"), "")
            icon_name = variant_string(props.get("IconName"), "")

            # Build the widget — vertical card layout
            btn = Gtk.Button()
            btn.get_style_context().add_class("tray-item")
            btn.set_relief(Gtk.ReliefStyle.NONE)
            btn.set_size_request(100, 72)

            vbox = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=4)
            vbox.set_valign(Gtk.Align.CENTER)
            vbox.set_halign(Gtk.Align.CENTER)

            # Icon
            pixbuf = load_icon_pixbuf(props, sni_id, icon_mapping)
            if pixbuf:
                img = Gtk.Image.new_from_pixbuf(pixbuf)
            else:
                img = Gtk.Image.new_from_icon_name("application-x-executable", Gtk.IconSize.DIALOG)
            vbox.pack_start(img, False, False, 0)

            # Label (short name)
            display = title[:14] if title else sni_id[:14]
            lbl = Gtk.Label(label=display)
            lbl.get_style_context().add_class("icon-label")
            lbl.set_max_width_chars(14)
            lbl.set_ellipsize(3)  # Pango.EllipsizeMode.END
            vbox.pack_start(lbl, False, False, 0)

            btn.add(vbox)

            # Tooltip
            tip_parts = [f"ID: {sni_id}"]
            if title:
                tip_parts.append(f"Title: {title}")
            if icon_name:
                tip_parts.append(f"Icon: {icon_name}")
            if tooltip_title:
                tip_parts.append(tooltip_title)
            if tooltip_desc:
                tip_parts.append(tooltip_desc)
            tip_parts.append(f"Bus: {item_id}")
            btn.set_tooltip_text("\n".join(tip_parts))

            # Click handlers
            btn.connect("clicked", self._on_activate, bus_name, path)
            btn.connect("button-press-event", self._on_button, bus_name, path)

            self.item_box.add(btn)

        self.show_all()

    def _on_activate(self, _btn, bus_name, path):
        """Left-click → activate."""
        try:
            conn = get_bus()
            conn.call_sync(
                bus_name, path,
                SNI_IFACE, "Activate",
                GLib.Variant("(ii)", (0, 0)),
                None,
                Gio.DBusCallFlags.NONE, 1000, None,
            )
        except Exception as e:
            print(f"activate error: {e}", file=sys.stderr)

    def _on_button(self, _btn, event, bus_name, path):
        """Right-click → secondary activate / context menu."""
        if event.button == 3:
            try:
                conn = get_bus()
                # Try ContextMenu first (has menu), then SecondaryActivate
                try:
                    conn.call_sync(
                        bus_name, path,
                        SNI_IFACE, "ContextMenu",
                        GLib.Variant("(ii)", (int(event.x_root), int(event.y_root))),
                        None,
                        Gio.DBusCallFlags.NONE, 1000, None,
                    )
                except Exception:
                    conn.call_sync(
                        bus_name, path,
                        SNI_IFACE, "SecondaryActivate",
                        GLib.Variant("(ii)", (int(event.x_root), int(event.y_root))),
                        None,
                        Gio.DBusCallFlags.NONE, 1000, None,
                    )
            except Exception as e:
                print(f"context menu error: {e}", file=sys.stderr)


def main():
    # Set Wayland app_id (→ Hyprland window class) before any widget is realized
    GLib.set_prgname("org.hyprland.traypanel")

    # If already running, toggle off
    import subprocess
    result = subprocess.run(
        ["hyprctl", "clients", "-j"], capture_output=True, text=True
    )
    if result.returncode == 0:
        import json
        clients = json.loads(result.stdout)
        for c in clients:
            if c.get("class") == "org.hyprland.traypanel":
                addr = c["address"]
                subprocess.run([
                    "hyprctl", "dispatch",
                    f"hl.dsp.focus({{ window = \"address:{addr}\" }})"
                ])
                subprocess.run(["hyprctl", "dispatch", "hl.dsp.window.close()"])
                return

    win = TrayPanel()
    win.connect("destroy", Gtk.main_quit)
    win.show_all()

    # Position: center of focused monitor
    win.move(800, 400)
    Gtk.main()


if __name__ == "__main__":
    main()
