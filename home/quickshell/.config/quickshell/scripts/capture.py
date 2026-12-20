#!/usr/bin/env python3
"""Capture a monitor, selected region or selected window with gpu-screen-recorder."""
from datetime import datetime
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile


def run(*args, **kwargs):
    # Quickshell Process stdin is an open pipe; slurp blocks waiting for stdin EOF
    # before mapping its selection overlay unless stdin is /dev/null (or input= is given).
    if "input" not in kwargs:
        kwargs.setdefault("stdin", subprocess.DEVNULL)
    return subprocess.run(args, capture_output=True, **kwargs)


def kill_stale_slurp():
    subprocess.run(["pkill", "-x", "slurp"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def copy_image_to_clipboard(path: Path) -> bool:
    # CRITICAL: redirect BOTH stdout & stderr to DEVNULL and detach session so wl-copy's
    # background clipboard daemon never inherits parent pipes and hangs Quickshell Process!
    with path.open("rb") as image:
        res = subprocess.run(
            ["wl-copy", "--type", "image/png"],
            stdin=image,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            start_new_session=True,
            timeout=5,
        )
        return res.returncode == 0


def screenshot(mode, save, copy, monitor=""):
    os.umask(0o077)
    temporary = None
    monitors = json.loads(subprocess.check_output(["hyprctl", "-j", "monitors"]))
    if mode == "monitor":
        target = monitor or next((m["name"] for m in monitors if m.get("focused")), "")
    elif mode == "region":
        kill_stale_slurp()
        pick = run("slurp", "-f", "%wx%h+%x+%y", text=True)
        if pick.returncode:
            return {"ok": False, "cancelled": True}
        target = pick.stdout.strip()
    elif mode == "window":
        kill_stale_slurp()
        visible = {m["activeWorkspace"]["id"] for m in monitors}
        visible.update(m.get("specialWorkspace", {}).get("id") for m in monitors)
        windows = json.loads(subprocess.check_output(["hyprctl", "-j", "clients"]))
        boxes = "\n".join(
            f'{w["at"][0]},{w["at"][1]} {w["size"][0]}x{w["size"][1]}'
            for w in windows
            if w.get("mapped") and not w.get("hidden") and w["workspace"]["id"] in visible
        )
        if not boxes:
            return {"ok": False, "error": "No visible windows to select."}
        pick = run("slurp", "-r", "-f", "%wx%h+%x+%y", input=boxes + "\n", text=True)
        if pick.returncode:
            return {"ok": False, "cancelled": True}
        target = pick.stdout.strip()
    else:
        return {"ok": False, "error": "Unknown capture mode."}

    if not target:
        return {"ok": False, "error": "No monitor or region selected."}

    if save:
        directory = Path.home() / "Pictures"
        directory.mkdir(parents=True, exist_ok=True)
        filename = directory / ("screenshot-" + datetime.now().strftime("%Y-%m-%d-%H-%M-%S") + ".png")
        if filename.exists():
            filename = directory / ("screenshot-" + datetime.now().strftime("%Y-%m-%d-%H-%M-%S-%f") + ".png")
    else:
        fd, name = tempfile.mkstemp(prefix="quickshell-shot-", suffix=".png", dir=os.environ.get("XDG_RUNTIME_DIR"))
        os.close(fd)
        filename = temporary = Path(name)

    try:
        capture = run("gpu-screen-recorder", "-w", target, "-c", "png", "-o", str(filename), timeout=30)
        if capture.returncode or not filename.exists() or filename.stat().st_size == 0:
            filename.unlink(missing_ok=True)
            return {"ok": False, "error": "gpu-screen-recorder could not capture this output."}
        copied = False
        if copy:
            copied = copy_image_to_clipboard(filename)
        if not save and not copied:
            return {"ok": False, "error": "Could not copy the screenshot to the Wayland clipboard."}
        return {
            "ok": True,
            "mode": mode,
            "saved": str(filename) if save else "",
            "copied": copied,
            "preview": str(filename) if save else "",
        }
    finally:
        if temporary:
            temporary.unlink(missing_ok=True)


if __name__ == "__main__":
    try:
        result = screenshot(sys.argv[1], sys.argv[2] == "1", sys.argv[3] == "1", sys.argv[4] if len(sys.argv) > 4 else "")
    except Exception as exc:
        result = {"ok": False, "error": str(exc)}
    print(json.dumps(result), flush=True)
