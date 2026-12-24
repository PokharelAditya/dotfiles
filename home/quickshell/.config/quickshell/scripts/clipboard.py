#!/usr/bin/env python3
"""Event-driven cliphist adapter. Contents stay in XDG_STATE_HOME, never argv."""
import json
import os
from pathlib import Path
import subprocess
import sys

os.umask(0o077)
STATE = Path(os.environ.get("XDG_STATE_HOME", str(Path.home() / ".local/state"))) / "quickshell"
CACHE = Path(os.environ.get("XDG_CACHE_HOME", str(Path.home() / ".cache"))) / "quickshell/clip-thumbs"
DB = STATE / "clipboard.db"
CLIP = ["cliphist", "-db-path", str(DB), "-max-items", "2147483647", "-preview-width", "300"]


def entries():
    try:
        return subprocess.check_output(CLIP + ["list"], text=True, errors="replace").splitlines()
    except subprocess.CalledProcessError:
        return []


def decode(line):
    return subprocess.check_output(CLIP + ["decode"], input=line.encode())


def mime_type(data):
    if data.startswith(b"\x89PNG"): return "image/png"
    if data.startswith(b"\xff\xd8\xff"): return "image/jpeg"
    if data.startswith((b"GIF87a", b"GIF89a")): return "image/gif"
    if data.startswith(b"RIFF") and data[8:12] == b"WEBP": return "image/webp"
    if data.startswith(b"BM"): return "image/bmp"
    return "text/plain;charset=utf-8"


def main():
    STATE.mkdir(parents=True, exist_ok=True)
    CACHE.mkdir(parents=True, exist_ok=True)
    action = sys.argv[1]
    old = Path(os.environ.get("XDG_CACHE_HOME", str(Path.home() / ".cache"))) / "cliphist/db"
    if not DB.exists() and old.is_file():
        import shutil
        shutil.copy2(old, DB)
        DB.chmod(0o600)
    if action == "store":
        if os.environ.get("CLIPBOARD_STATE") not in ("sensitive", "nil", "clear"):
            subprocess.run(CLIP + ["store"], check=True)
            print("stored", flush=True)
    elif action == "list":
        texts, images = [], []
        for line in entries():
            if "\t" not in line:
                continue
            cid, preview = line.split("\t", 1)
            image = preview.startswith("[[ binary data") and any(
                t in preview.lower() for t in ("png", "jpeg", "jpg", "gif", "webp", "bmp", "image")
            )
            if image:
                thumbnail = CACHE / (cid + ".img")
                images.append({"id": cid, "meta": preview, "thumb": thumbnail.as_uri(), "cached": thumbnail.is_file()})
            else:
                texts.append({"id": cid, "preview": preview})
        print(json.dumps({"texts": texts, "images": images}), flush=True)
    elif action in ("copy", "delete", "thumbnail"):
        cid = sys.argv[2]
        line = next((line for line in entries() if line.split("\t", 1)[0] == cid), None)
        if line is None:
            return
        thumbnail = CACHE / (cid + ".img")
        if action == "copy":
            data = decode(line)
            # CRITICAL: DEVNULL stdout/stderr + start_new_session so wl-copy daemon never hangs parent Process!
            subprocess.run(
                ["wl-copy", "--type", mime_type(data)],
                input=data,
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
                start_new_session=True,
                check=True,
            )
        elif action == "delete":
            subprocess.run(CLIP + ["delete"], input=line.encode(), check=True)
            thumbnail.unlink(missing_ok=True)
        elif not thumbnail.exists():
            data = decode(line)
            try:
                import gi
                gi.require_version("GdkPixbuf", "2.0")
                from gi.repository import GdkPixbuf
                loader = GdkPixbuf.PixbufLoader.new()
                loader.set_size(300, 200)
                loader.write(data)
                loader.close()
                loader.get_pixbuf().savev(str(thumbnail), "png", [], [])
            except Exception:
                thumbnail.write_bytes(data)
    elif action == "wipe":
        subprocess.run(CLIP + ["wipe"], check=True)
        for thumbnail in CACHE.glob("*.img"):
            thumbnail.unlink()
        subprocess.run(
            ["wl-copy", "--clear"],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            start_new_session=True,
            check=False,
        )


if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        print("Clipboard operation failed: " + type(exc).__name__, file=sys.stderr)
        sys.exit(1)
