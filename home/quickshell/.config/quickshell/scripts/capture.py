#!/usr/bin/env python3
"""Capture physical monitors with GSR and Wayland-only sources via the compositor."""
from datetime import datetime
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import time


def run(*args, **kwargs):
    # Quickshell Process stdin is an open pipe; slurp blocks waiting for stdin EOF
    # before mapping its selection overlay unless stdin is /dev/null (or input= is given).
    if "input" not in kwargs:
        kwargs.setdefault("stdin", subprocess.DEVNULL)
    return subprocess.run(args, capture_output=True, **kwargs)


def hypr(query):
    return json.loads(subprocess.check_output(["hyprctl", "-j", query]))


def workspace_key(workspace):
    # Hyprland's Lua IPC omits numeric IDs on special workspaces, including
    # named/icon workspaces. Older Hyprland versions still provide negative IDs.
    return workspace.get("address") or workspace.get("name") or workspace.get("id") or None


def selectable_windows(monitors):
    # Don't give slurp overlapping boxes from behind a special workspace.
    visible = set()
    special_outputs = set()
    for monitor in monitors:
        special = workspace_key(monitor.get("specialWorkspace") or {})
        if special:
            special_outputs.add(monitor.get("id"))
        visible.add(special or workspace_key(monitor["activeWorkspace"]))
    visible.discard(None)
    windows = {}
    for w in hypr("clients"):
        pinned = w.get("pinned") and w.get("monitor") not in special_outputs
        if not w.get("mapped") or w.get("hidden") or not (pinned or workspace_key(w["workspace"]) in visible):
            continue
        x, y = map(int, w["at"])
        width, height = map(int, w["size"])
        if width > 0 and height > 0:
            windows[w["address"]] = (x, y, width, height)
    return windows


def pick_window(monitors):
    windows = selectable_windows(monitors)
    if not windows:
        raise ValueError("No visible windows to select.")

    # Return the client itself, not a crop of whatever happens to cover it.
    boxes = "".join(f"{x},{y} {w}x{h} {addr}\n" for addr, (x, y, w, h) in windows.items())
    pick = run("slurp", "-r", "-f", "%l", input=boxes, text=True)
    address = pick.stdout.strip()
    if pick.returncode or not address:
        if pick.stderr.strip() and "cancel" not in pick.stderr.lower():
            raise RuntimeError(pick.stderr.strip())
        return None, None
    x, y, width, height = windows[address]
    return address, f"{width}x{height}+{x}+{y}"


def virtual_source(monitors, target):
    """Resolve non-KMS outputs (e.g. Sunshine's huaweiTab) and crops on them."""
    region = re.fullmatch(r"(\d+)x(\d+)\+(-?\d+)\+(-?\d+)", target)
    for m in monitors:
        if region:
            w, h, x, y = map(int, region.groups())
            scale = m.get("scale", 1)
            left, top = round((x - m["x"]) * scale), round((y - m["y"]) * scale)
            if not (0 <= left < m["width"] and 0 <= top < m["height"]):
                continue
            crop = f"crop={round(w * scale)}:{round(h * scale)}:{left}:{top}"
        elif target == m["name"]:
            crop = ""
        else:
            continue
        backend = m.get("hardwareDetails", {}).get("backend", "drm")
        return (m["name"], crop) if backend.lower() != "drm" else None
    if not region:
        raise ValueError(f"Display disconnected: {target}")
    return None


def wayland_helper():
    # Build only on first use of a compositor-only source, never at shell startup.
    source = Path(__file__).with_name("wayland-frames.c")
    cache = Path(os.environ.get("XDG_CACHE_HOME") or Path.home() / ".cache") / "quickshell"
    binary = cache / "wayland-frames"
    if binary.is_file() and binary.stat().st_mtime_ns >= source.stat().st_mtime_ns:
        return binary
    cache.mkdir(parents=True, exist_ok=True, mode=0o700)
    protocols = [Path("/usr/share/hyprland-protocols/protocols/hyprland-toplevel-export-v1.xml")]
    for name in ("ext-image-capture-source", "ext-image-copy-capture"):
        protocols.append(Path("/usr/share/wayland-protocols/staging") / name / f"{name}-v1.xml")
    with tempfile.TemporaryDirectory(dir=cache) as tmp:
        generated = []
        for xml in protocols:
            base = Path(tmp) / xml.stem
            subprocess.run(["wayland-scanner", "client-header", xml, base.with_suffix(".h")], check=True)
            subprocess.run(["wayland-scanner", "private-code", xml, base.with_suffix(".c")], check=True)
            generated.append(base.with_suffix(".c"))
        built = Path(tmp) / binary.name
        subprocess.run(["cc", "-O2", "-I", tmp, source, *generated, "-lwayland-client", "-o", built], check=True)
        built.replace(binary)
    return binary


def wayland_capture(kind, name, output, crop="", fps=0, quality="high", audio=""):
    # A one-line format header is followed by tightly packed native frames.
    # Keep the raw video pipe between the two native processes, out of Python/QML.
    frames = subprocess.Popen([wayland_helper(), kind, name, str(fps)], stdout=subprocess.PIPE, bufsize=0)
    try:
        header = frames.stdout.readline(80).decode().split()
        if len(header) != 2:
            raise RuntimeError(f"No frame available from {kind} {name}.")
        fmt, size = header
        args = ["ffmpeg", "-hide_banner", "-loglevel", "error", "-nostdin", "-y", "-f", "rawvideo",
                "-pixel_format", fmt, "-video_size", size, "-framerate", str(fps or 1), "-i", "pipe:0"]
        for device in filter(None, audio.split("|")):
            source = "@DEFAULT_MONITOR@" if device == "default_output" else "@DEFAULT_SOURCE@"
            args.extend(["-f", "pulse", "-i", source])
        if crop:
            # H.264 requires even dimensions; keep still-image crops pixel exact.
            args.extend(["-vf", crop + (",pad=ceil(iw/2)*2:ceil(ih/2)*2" if fps else "")])
        if fps:
            args.extend(["-map", "0:v"])
            if "|" in audio:
                args.extend(["-filter_complex", "[1:a][2:a]amix=inputs=2:duration=longest[mix]", "-map", "[mix]"])
            elif audio:
                args.extend(["-map", "1:a"])
            if audio:
                args.extend(["-c:a", "aac", "-shortest"])
            args.extend(["-c:v", "h264_nvenc", "-tune", "ll", "-delay", "0",
                         "-qp", "18" if quality == "very_high" else "23", str(output)])
            # Quickshell signals this exact PID to stop and finalize the MP4.
            os.dup2(frames.stdout.fileno(), 0)
            os.execvp(args[0], args)
        result = subprocess.run([*args, "-frames:v", "1", str(output)], stdin=frames.stdout, timeout=10)
        if result.returncode:
            raise RuntimeError("Wayland screenshot failed")
    finally:
        frames.stdout.close()
        if frames.poll() is None:
            frames.terminate()
        frames.wait()


def record(target, fps, quality, filename, audio):
    os.umask(0o077)
    Path(filename).parent.mkdir(parents=True, exist_ok=True)
    virtual = virtual_source(hypr("monitors"), target)
    if virtual:
        name, crop = virtual
        return wayland_capture("output", name, filename, crop, int(fps), quality, audio)
    args = ["gpu-screen-recorder", "-w", target, "-f", fps, "-q", quality, "-c", "mp4", "-o", filename]
    if audio:
        args.extend(["-a", audio])
    os.execvp(args[0], args)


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


def screenshot(mode, save, copy, monitor="", delay=0):
    os.umask(0o077)
    temporary = None
    monitors = hypr("monitors")
    window = None
    if mode == "monitor":
        target = monitor or next((m["name"] for m in monitors if m.get("focused")), "")
    elif mode == "region":
        pick = run("slurp", "-f", "%wx%h+%x+%y", text=True)
        if pick.returncode:
            return {"ok": False, "cancelled": True}
        target = pick.stdout.strip()
    elif mode == "window":
        window, target = pick_window(monitors)
        if not window:
            return {"ok": False, "cancelled": True}
    else:
        return {"ok": False, "error": "Unknown capture mode."}

    if not target:
        return {"ok": False, "error": "No monitor or region selected."}

    if delay > 0:
        time.sleep(delay)
        monitors = hypr("monitors")
        if window:
            # Follow the selected window if it moved, and never fall back to a
            # stale crop of a different application if the user closed it.
            box = selectable_windows(monitors).get(window)
            if not box:
                return {"ok": False, "error": "Selected window is no longer visible."}
            x, y, width, height = box
            target = f"{width}x{height}+{x}+{y}"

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
        if window:
            try:
                wayland_capture("window", window, filename)
            except (OSError, ValueError, RuntimeError, subprocess.SubprocessError):
                # Older compositors without toplevel export can still capture the visible box.
                filename.unlink(missing_ok=True)
        if not filename.exists() or not filename.stat().st_size:
            virtual = virtual_source(monitors, target)
            if virtual:
                wayland_capture("output", virtual[0], filename, virtual[1])
            else:
                capture = run("gpu-screen-recorder", "-w", target, "-c", "png", "-o", str(filename), timeout=30)
                if capture.returncode:
                    filename.unlink(missing_ok=True)
                    return {"ok": False, "error": "gpu-screen-recorder could not capture this output."}
        if not filename.exists() or not filename.stat().st_size:
            return {"ok": False, "error": "No image received from the compositor."}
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
    if sys.argv[1] == "record":
        try:
            record(*sys.argv[2:])
        except (OSError, ValueError, RuntimeError, subprocess.SubprocessError) as exc:
            sys.exit(str(exc))
        sys.exit(0)
    try:
        result = screenshot(sys.argv[1], sys.argv[2] == "1", sys.argv[3] == "1",
                            sys.argv[4] if len(sys.argv) > 4 else "", int(sys.argv[5]) if len(sys.argv) > 5 else 0)
    except KeyboardInterrupt:
        result = {"ok": False, "cancelled": True}
    except Exception as exc:
        result = {"ok": False, "error": str(exc)}
    print(json.dumps(result), flush=True)
