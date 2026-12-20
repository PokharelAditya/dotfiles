#!/usr/bin/env python3
"""Zero-polling D-Bus listener for asusd platform profile (Quiet / Balanced / Performance)."""
import ctypes
import json
import os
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

ACPI_PROFILE_PATH = "/sys/firmware/acpi/platform_profile"
# asusd PlatformProfile uint32 enum (rog-platform ThrottlePolicy)
CODE_MAP = {
    0: "balanced",
    1: "performance",
    2: "quiet",
    3: "custom",
}


def read_acpi_profile():
    try:
        with open(ACPI_PROFILE_PATH, "r", encoding="utf-8") as f:
            val = f.read().strip().lower()
            if val in ("quiet", "low-power"):
                return "quiet"
            if val in ("balanced", "balanced-performance"):
                return "balanced"
            if val == "performance":
                return "performance"
            return val
    except OSError:
        return ""


def emit(available: bool, profile: str, code: int = -1):
    print(json.dumps({"available": available, "profile": profile, "code": code}), flush=True)


def main():
    set_pdeathsig()
    dbus.mainloop.glib.DBusGMainLoop(set_as_default=True)
    try:
        bus = dbus.SystemBus()
        obj = bus.get_object("xyz.ljones.Asusd", "/xyz/ljones")
        props = dbus.Interface(obj, "org.freedesktop.DBus.Properties")
    except Exception:
        acpi = read_acpi_profile()
        emit(bool(acpi), acpi or "balanced", -1)
        sys.exit(0)

    def resolve_name(code: int) -> str:
        acpi = read_acpi_profile()
        if acpi in ("quiet", "balanced", "performance"):
            return acpi
        return CODE_MAP.get(int(code), "balanced")

    try:
        cur = int(props.Get("xyz.ljones.Platform", "PlatformProfile"))
        emit(True, resolve_name(cur), cur)
    except Exception:
        emit(True, read_acpi_profile() or "balanced", -1)

    def on_props_changed(iface, changed, invalidated):
        if iface == "xyz.ljones.Platform" and "PlatformProfile" in changed:
            code = int(changed["PlatformProfile"])
            emit(True, resolve_name(code), code)

    bus.add_signal_receiver(
        on_props_changed,
        dbus_interface="org.freedesktop.DBus.Properties",
        signal_name="PropertiesChanged",
        bus_name="xyz.ljones.Asusd",
        path="/xyz/ljones",
    )

    # Reuse this D-Bus connection for suspend accounting; no extra polling process.
    bus.add_signal_receiver(
        lambda sleeping: print(json.dumps({"sleeping": bool(sleeping)}), flush=True),
        dbus_interface="org.freedesktop.login1.Manager",
        signal_name="PrepareForSleep",
        bus_name="org.freedesktop.login1",
        path="/org/freedesktop/login1",
    )

    loop = GLib.MainLoop()
    try:
        loop.run()
    except KeyboardInterrupt:
        pass


if __name__ == "__main__":
    main()
