#!/usr/bin/env python3
"""Zero-polling D-Bus listener for asusd platform profile + Aura keyboard backlight."""
import ctypes
import json
import signal
import sys
import xml.etree.ElementTree as ET

import dbus
import dbus.mainloop.glib
from gi.repository import GLib


def set_pdeathsig():
    try:
        ctypes.CDLL("libc.so.6").prctl(1, signal.SIGTERM)
    except Exception:
        pass


ACPI_PROFILE_PATH = "/sys/firmware/acpi/platform_profile"
KBD_SYSFS_PATH = "/sys/class/leds/asus::kbd_backlight/brightness"
KBD_SYSFS_MAX_PATH = "/sys/class/leds/asus::kbd_backlight/max_brightness"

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


def read_sysfs_kbd():
    try:
        with open(KBD_SYSFS_PATH, "r", encoding="utf-8") as f:
            cur = int(f.read().strip())
        with open(KBD_SYSFS_MAX_PATH, "r", encoding="utf-8") as f:
            mx = int(f.read().strip())
        return cur, mx
    except Exception:
        return -1, 3


def discover_aura_path(bus):
    try:
        aura_root = bus.get_object("xyz.ljones.Asusd", "/xyz/ljones/aura")
        xml_str = dbus.Interface(aura_root, "org.freedesktop.DBus.Introspectable").Introspect()
        tree = ET.fromstring(xml_str)
        for child in tree.findall("node"):
            name = child.attrib.get("name", "")
            if name:
                return f"/xyz/ljones/aura/{name}"
    except Exception:
        pass
    return "/xyz/ljones/aura/tuf"


def emit(payload: dict):
    print(json.dumps(payload), flush=True)


def main():
    set_pdeathsig()
    dbus.mainloop.glib.DBusGMainLoop(set_as_default=True)
    try:
        bus = dbus.SystemBus()
        obj = bus.get_object("xyz.ljones.Asusd", "/xyz/ljones")
        props = dbus.Interface(obj, "org.freedesktop.DBus.Properties")
    except Exception:
        acpi = read_acpi_profile()
        cur_k, max_k = read_sysfs_kbd()
        emit({
            "available": bool(acpi),
            "profile": acpi or "balanced",
            "code": -1,
            "kbdAvailable": cur_k >= 0,
            "kbdBrightness": max(0, cur_k),
            "kbdMax": max_k,
            "auraPath": "",
        })
        sys.exit(0)

    def resolve_name(code: int) -> str:
        acpi = read_acpi_profile()
        if acpi in ("quiet", "balanced", "performance"):
            return acpi
        return CODE_MAP.get(int(code), "balanced")

    # Initial platform profile
    try:
        cur = int(props.Get("xyz.ljones.Platform", "PlatformProfile"))
        emit({"available": True, "profile": resolve_name(cur), "code": cur})
    except Exception:
        emit({"available": True, "profile": read_acpi_profile() or "balanced", "code": -1})

    # Initial Aura keyboard backlight discovery + read
    aura_path = discover_aura_path(bus)
    kbd_ok = False
    try:
        aura_obj = bus.get_object("xyz.ljones.Asusd", aura_path)
        aura_props = dbus.Interface(aura_obj, "org.freedesktop.DBus.Properties")
        kbd_cur = int(aura_props.Get("xyz.ljones.Aura", "Brightness"))
        try:
            supported = [int(x) for x in aura_props.Get("xyz.ljones.Aura", "SupportedBrightness")]
            kbd_max = max(supported) if supported else 3
        except Exception:
            kbd_max = 3
        kbd_ok = True
        emit({
            "kbdAvailable": True,
            "kbdBrightness": kbd_cur,
            "kbdMax": kbd_max,
            "auraPath": aura_path,
        })
    except Exception:
        cur_k, max_k = read_sysfs_kbd()
        if cur_k >= 0:
            emit({
                "kbdAvailable": True,
                "kbdBrightness": cur_k,
                "kbdMax": max_k,
                "auraPath": "",
            })

    def on_platform_props_changed(iface, changed, invalidated):
        if iface == "xyz.ljones.Platform" and "PlatformProfile" in changed:
            code = int(changed["PlatformProfile"])
            emit({"available": True, "profile": resolve_name(code), "code": code})

    bus.add_signal_receiver(
        on_platform_props_changed,
        dbus_interface="org.freedesktop.DBus.Properties",
        signal_name="PropertiesChanged",
        bus_name="xyz.ljones.Asusd",
        path="/xyz/ljones",
    )

    if kbd_ok:
        def on_aura_props_changed(iface, changed, invalidated):
            if iface == "xyz.ljones.Aura" and "Brightness" in changed:
                lvl = int(changed["Brightness"])
                emit({
                    "kbdAvailable": True,
                    "kbdBrightness": lvl,
                    "auraPath": aura_path,
                })

        bus.add_signal_receiver(
            on_aura_props_changed,
            dbus_interface="org.freedesktop.DBus.Properties",
            signal_name="PropertiesChanged",
            bus_name="xyz.ljones.Asusd",
            path=aura_path,
        )

    # Reuse this D-Bus connection for suspend accounting; no extra polling process.
    bus.add_signal_receiver(
        lambda sleeping: emit({"sleeping": bool(sleeping)}),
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
