#!/usr/bin/env python3
"""No-op notification daemon ("black hole").

Owns org.freedesktop.Notifications so that applications can send
notifications without errors, but displays nothing. The QuickShell media
capsule picks the Notify calls up via dbus-monitor and shows them instead.

Replaces dunst (masked) — run once per session, e.g. from hyprland.lua:
    pgrep -f notif-blackhole.py || nohup python3 .../notif-blackhole.py &
"""

import gi
gi.require_version("Gio", "2.0")
from gi.repository import Gio, GLib

NODE_XML = """
<node>
  <interface name="org.freedesktop.Notifications">
    <method name="GetCapabilities">
      <arg direction="out" type="as"/>
    </method>
    <method name="Notify">
      <arg direction="in"  type="s"   name="app_name"/>
      <arg direction="in"  type="u"   name="replaces_id"/>
      <arg direction="in"  type="s"   name="app_icon"/>
      <arg direction="in"  type="s"   name="summary"/>
      <arg direction="in"  type="s"   name="body"/>
      <arg direction="in"  type="as"  name="actions"/>
      <arg direction="in"  type="a{sv}" name="hints"/>
      <arg direction="in"  type="i"   name="expire_timeout"/>
      <arg direction="out" type="u"   name="id"/>
    </method>
    <method name="CloseNotification">
      <arg direction="in" type="u" name="id"/>
    </method>
    <method name="GetServerInformation">
      <arg direction="out" type="s"/>
      <arg direction="out" type="s"/>
      <arg direction="out" type="s"/>
      <arg direction="out" type="s"/>
    </method>
  </interface>
</node>
"""

_next_id = 0


def on_method_call(connection, sender, path, interface, method, params, invocation):
    global _next_id
    if method == "Notify":
        _next_id += 1
        invocation.return_value(GLib.Variant("(u)", (_next_id,)))
    elif method == "GetCapabilities":
        invocation.return_value(GLib.Variant("(as)", (["body"],)))
    elif method == "GetServerInformation":
        invocation.return_value(
            GLib.Variant("(ssss)", ("blackhole", "none", "1.0", "1.2"))
        )
    else:  # CloseNotification and anything else: succeed silently
        invocation.return_value(None)


def on_bus_acquired(connection, name):
    node = Gio.DBusNodeInfo.new_for_xml(NODE_XML)
    connection.register_object(
        "/org/freedesktop/Notifications",
        node.interfaces[0],
        on_method_call,
        None,
        None,
    )
    print("blackhole: owns", name)


def on_name_lost(connection, name):
    # Another daemon owns the name — exit so it stays in charge.
    print("blackhole: lost", name, "— exiting")
    raise SystemExit(0)


def main():
    Gio.bus_own_name(
        Gio.BusType.SESSION,
        "org.freedesktop.Notifications",
        Gio.BusNameOwnerFlags.NONE,
        on_bus_acquired,
        None,
        on_name_lost,
    )
    GLib.MainLoop().run()


if __name__ == "__main__":
    main()
