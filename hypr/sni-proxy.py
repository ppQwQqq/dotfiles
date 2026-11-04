#!/usr/bin/env python3
"""
SNI Pixmap Saver — extracts pixmaps from pixmap-only StatusNotifierItem
items and saves them as PNG files with a JSON mapping for Quickshell.

Unlike the old proxy, this does NOT register replacement D-Bus objects
(no duplicate tray entries). It just saves PNGs and writes a mapping
file that Quickshell reads to load icons via file:// URLs.

Quickshell 0.3.1's image://qspixmap/ provider reports Image.Ready even
for null/empty pixmaps. This script bypasses that entirely.

Usage: python3 sni-proxy.py [--once]
  --once: process current items and exit (no GLib loop)
"""

import os
import sys
import struct
import json
import signal
from pathlib import Path

import gi
gi.require_version('Gio', '2.0')
gi.require_version('GLib', '2.0')
from gi.repository import Gio, GLib

# D-Bus names
WATCHER_BUS_NAME = 'org.kde.StatusNotifierWatcher'
WATCHER_PATH = '/StatusNotifierWatcher'
WATCHER_IFACE = 'org.kde.StatusNotifierWatcher'
SNI_IFACE = 'org.kde.StatusNotifierItem'
PROPERTIES_IFACE = 'org.freedesktop.DBus.Properties'

# Where to save converted icons
ICON_DIR = Path.home() / '.local' / 'share' / 'icons' / 'hicolor' / '48x48' / 'apps'
ICON_DIR.mkdir(parents=True, exist_ok=True)

# Mapping file for Quickshell
MAPPING_PATH = Path.home() / '.config' / 'quickshell' / 'hyprbar' / 'sni-icons.json'

# Track processed items: item_id -> png_path
icon_map = {}


def get_bus():
    return Gio.bus_get_sync(Gio.BusType.SESSION, None)


def get_all_properties(conn, bus_name, path):
    """Get all SNI properties."""
    try:
        result = conn.call_sync(
            bus_name, path,
            PROPERTIES_IFACE, 'GetAll',
            GLib.Variant('(s)', (SNI_IFACE,)),
            GLib.VariantType('(a{sv})'),
            Gio.DBusCallFlags.NONE, 2000, None
        )
        if result:
            dict_val = result.get_child_value(0)
            props = {}
            for i in range(dict_val.n_children()):
                entry = dict_val.get_child_value(i)
                key = entry.get_child_value(0).get_string()
                val = entry.get_child_value(1).get_variant()
                props[key] = val
            return props
    except Exception as e:
        print(f"  Error getting properties: {e}", file=sys.stderr)
    return None


def argb_to_rgba(argb_bytes):
    """Convert ARGB (Qt format) to RGBA bytes."""
    if len(argb_bytes) % 4 != 0:
        return None
    rgba = bytearray(len(argb_bytes))
    for i in range(0, len(argb_bytes), 4):
        a = argb_bytes[i]
        r = argb_bytes[i+1]
        g = argb_bytes[i+2]
        b = argb_bytes[i+3]
        rgba[i] = r
        rgba[i+1] = g
        rgba[i+2] = b
        rgba[i+3] = a
    return bytes(rgba)


def save_pixmap_as_png(width, height, argb_data, output_path):
    """Save ARGB pixmap data as PNG using pure Python."""
    rgba_data = argb_to_rgba(argb_data)
    if not rgba_data:
        return False

    try:
        import zlib

        def write_png(f, w, h, rgba):
            f.write(b'\x89PNG\r\n\x1a\n')

            def chunk(chunk_type, data):
                f.write(struct.pack('>I', len(data)))
                f.write(chunk_type)
                f.write(data)
                crc = zlib.crc32(chunk_type + data) & 0xffffffff
                f.write(struct.pack('>I', crc))

            ihdr = struct.pack('>IIBBBBB', w, h, 8, 6, 0, 0, 0)
            chunk(b'IHDR', ihdr)

            raw = b''
            stride = w * 4
            for y in range(h):
                raw += b'\x00'
                raw += rgba[y*stride:(y+1)*stride]
            compressed = zlib.compress(raw, 9)
            chunk(b'IDAT', compressed)

            chunk(b'IEND', b'')

        with open(str(output_path), 'wb') as f:
            write_png(f, width, height, rgba_data)
        return True
    except Exception as e:
        print(f"  PNG write failed: {e}", file=sys.stderr)
        return False


def extract_largest_pixmap(props):
    """Extract the largest pixmap from IconPixmap property."""
    pixmap_prop = props.get('IconPixmap')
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
    except Exception as e:
        print(f"  Error extracting pixmap: {e}", file=sys.stderr)
        return None, None, None


def get_registered_items(conn):
    """Get list of registered SNI items from the watcher."""
    try:
        result = conn.call_sync(
            WATCHER_BUS_NAME, WATCHER_PATH,
            PROPERTIES_IFACE, 'Get',
            GLib.Variant('(ss)', (WATCHER_IFACE, 'RegisteredStatusNotifierItems')),
            GLib.VariantType('(v)'),
            Gio.DBusCallFlags.NONE, 500, None
        )
        if result:
            val = result.get_child_value(0).get_variant()
            items = []
            for i in range(val.n_children()):
                items.append(val.get_child_value(i).get_string())
            return items
    except Exception:
        pass
    return []


def parse_item_id(item_id):
    """Parse SNI item ID into (bus_name, object_path)."""
    parts = item_id.split('/', 1)
    if len(parts) == 2:
        return parts[0], '/' + parts[1]
    return item_id, '/StatusNotifierItem'


def sanitize_filename(name):
    """Sanitize a string for use as a filename."""
    safe = name
    for ch in '/:.':
        safe = safe.replace(ch, '_')
    return safe


def process_item(conn, item_id):
    """Process a single SNI item. Saves PNG if pixmap-only. Returns True if saved."""
    if item_id in icon_map:
        return False  # Already processed

    # Skip our own proxy items (stale from old runs)
    if '/org/sni/proxy/' in item_id:
        return False

    bus_name, path = parse_item_id(item_id)

    props = get_all_properties(conn, bus_name, path)
    if not props:
        print(f"  Could not get properties for {item_id}")
        return False

    # Get the Id property — this is what QML uses as modelData.id
    id_val = props.get('Id')
    sni_id = id_val.get_string() if id_val else item_id

    icon_name_val = props.get('IconName')
    has_icon_name = icon_name_val and icon_name_val.get_string()

    icon_pixmap = props.get('IconPixmap')
    has_pixmap = False
    if icon_pixmap:
        try:
            has_pixmap = icon_pixmap.n_children() > 0
        except:
            pass

    title_val = props.get('Title')
    title = title_val.get_string() if title_val else item_id

    print(f"  [{sni_id}] Title={title!r}, IconName={has_icon_name!r}, IconPixmap={has_pixmap}")

    if has_icon_name:
        print(f"  → Has IconName, skipping")
        return False

    if not has_pixmap:
        print(f"  → No IconName and no IconPixmap, nothing to save")
        return False

    # This is a pixmap-only item — extract and save
    w, h, data = extract_largest_pixmap(props)
    if not data:
        print(f"  → Could not extract pixmap data")
        return False

    # Use the SNI Id as the filename basis
    safe_id = sanitize_filename(sni_id)
    icon_filename = f"sni_{safe_id}.png"
    icon_path = ICON_DIR / icon_filename

    if not save_pixmap_as_png(w, h, data, icon_path):
        print(f"  → Failed to save pixmap")
        return False

    print(f"  → Saved {w}x{h} pixmap to {icon_path}")

    # Use sni_id as the key — matches modelData.id in Quickshell tray delegate
    icon_map[sni_id] = str(icon_path)
    return True


def save_mapping():
    """Save the icon mapping JSON file."""
    with open(MAPPING_PATH, 'w') as f:
        json.dump(icon_map, f, indent=2)
    print(f"Mapping saved to {MAPPING_PATH}")


def cleanup(signum=None, frame=None):
    """Clean up on exit."""
    print("\nExiting pixmap saver.")
    sys.exit(0)


def main():
    signal.signal(signal.SIGINT, cleanup)
    signal.signal(signal.SIGTERM, cleanup)

    one_shot = '--once' in sys.argv

    conn = get_bus()
    items = get_registered_items(conn)
    print(f"Found {len(items)} registered SNI items:")

    saved = 0
    for item_id in items:
        print(f"\n  Processing: {item_id}")
        if process_item(conn, item_id):
            saved += 1

    print(f"\nSaved {saved} pixmap icons.")

    if saved > 0 or icon_map:
        save_mapping()

    if one_shot:
        print("One-shot mode, exiting.")
        return

    print("\nWatching for new items... (Ctrl+C to stop)")

    # Monitor for new items
    def on_signal(conn, sender, path, iface, signal_name, params):
        if signal_name == 'StatusNotifierItemRegistered':
            new_item = params.get_child_value(0).get_string()
            print(f"\nNew item registered: {new_item}")
            if process_item(conn, new_item):
                save_mapping()

    conn.signal_subscribe(
        WATCHER_BUS_NAME,
        WATCHER_IFACE,
        'StatusNotifierItemRegistered',
        WATCHER_PATH,
        None,
        Gio.DBusSignalFlags.NONE,
        on_signal
    )

    loop = GLib.MainLoop()
    try:
        loop.run()
    except KeyboardInterrupt:
        cleanup()


if __name__ == '__main__':
    main()
