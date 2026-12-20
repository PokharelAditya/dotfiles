#!/usr/bin/env python3
"""Zero-polling session D-Bus listener for playerctld MRU player order."""
import ctypes
import json
import signal
import sys

import dbus
import dbus.mainloop.glib
from gi.repository import GLib


def set_pdeathsig():
    try:
        ctypes.CDLL("libc.so.6").prctl(1, signal.SIGTERM)
    except Exception:
        pass


BUS_NAME = "org.mpris.MediaPlayer2.playerctld"
OBJ_PATH = "/org/mpris/MediaPlayer2"
IFACE = "com.github.altdesktop.playerctld"


def emit_order(names):
    clean = [str(n) for n in names if str(n) and str(n) != BUS_NAME]
    print(json.dumps({"order": clean}), flush=True)


def main():
    set_pdeathsig()
    dbus.mainloop.glib.DBusGMainLoop(set_as_default=True)
    bus = dbus.SessionBus()

    def fetch_and_emit():
        try:
            obj = bus.get_object(BUS_NAME, OBJ_PATH)
            props = dbus.Interface(obj, "org.freedesktop.DBus.Properties")
            names = props.Get(IFACE, "PlayerNames")
            emit_order(names)
        except Exception:
            emit_order([])

    fetch_and_emit()

    def on_props_changed(iface, changed, invalidated):
        if iface == IFACE and "PlayerNames" in changed:
            emit_order(changed["PlayerNames"])

    def on_active_change_end(_name):
        fetch_and_emit()

    def on_name_owner_changed(name, old_owner, new_owner):
        if name == BUS_NAME and new_owner:
            fetch_and_emit()

    bus.add_signal_receiver(
        on_props_changed,
        dbus_interface="org.freedesktop.DBus.Properties",
        signal_name="PropertiesChanged",
        bus_name=BUS_NAME,
        path=OBJ_PATH,
    )
    bus.add_signal_receiver(
        on_active_change_end,
        dbus_interface=IFACE,
        signal_name="ActivePlayerChangeEnd",
        bus_name=BUS_NAME,
        path=OBJ_PATH,
    )
    bus.add_signal_receiver(
        on_name_owner_changed,
        dbus_interface="org.freedesktop.DBus",
        signal_name="NameOwnerChanged",
        arg0=BUS_NAME,
    )

    loop = GLib.MainLoop()
    try:
        loop.run()
    except KeyboardInterrupt:
        pass


if __name__ == "__main__":
    main()
