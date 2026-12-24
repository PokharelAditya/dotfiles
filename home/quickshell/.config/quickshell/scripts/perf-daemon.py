#!/usr/bin/env python3
"""Low-resource telemetry daemon for Quickshell performance bars & detail panel.
Runs ONLY while performance bars or the performance panel are visible; zero subprocesses per tick.
MUX-aware: never wakes a suspended NVIDIA dGPU.
"""
import ctypes
import glob
import json
import os
import select
import shutil
import signal
import sys
import time


def set_pdeathsig():
    try:
        ctypes.CDLL("libc.so.6").prctl(1, signal.SIGTERM)
    except Exception:
        pass


class NvmlUtil(ctypes.Structure):
    _fields_ = [("gpu", ctypes.c_uint), ("memory", ctypes.c_uint)]


class NvmlMem(ctypes.Structure):
    _fields_ = [
        ("total", ctypes.c_ulonglong),
        ("free", ctypes.c_ulonglong),
        ("used", ctypes.c_ulonglong),
    ]


class DgpuReader:
    def __init__(self):
        self.nvml = None
        self.nvml_inited = False
        self.handle = None
        self.drm_power_path = self._find_nvidia_drm_power()

    def _find_nvidia_drm_power(self):
        for vendor_path in sorted(glob.glob("/sys/class/drm/card*/device/vendor")):
            try:
                with open(vendor_path, "r") as f:
                    if f.read().strip().lower() == "0x10de":
                        return os.path.join(os.path.dirname(vendor_path), "power", "runtime_status")
            except OSError:
                continue
        return None

    def _is_dgpu_awake(self):
        if not self.drm_power_path or not os.path.exists(self.drm_power_path):
            self.drm_power_path = self._find_nvidia_drm_power()
        if not self.drm_power_path:
            return False
        try:
            with open(self.drm_power_path, "r") as f:
                return f.read().strip().lower() == "active"
        except OSError:
            return False

    def _ensure_nvml(self):
        if self.nvml_inited:
            return self.handle is not None
        try:
            self.nvml = ctypes.CDLL("libnvidia-ml.so.1")
            if self.nvml.nvmlInit_v2() != 0:
                return False
            handle = ctypes.c_void_p()
            if self.nvml.nvmlDeviceGetHandleByIndex_v2(0, ctypes.byref(handle)) != 0:
                self.nvml.nvmlShutdown()
                return False
            self.handle = handle
            self.nvml_inited = True
            return True
        except Exception:
            self.nvml_inited = False
            self.handle = None
            return False

    def _empty(self):
        return {
            "available": False,
            "usage": 0,
            "temp": 0,
            "vram": 0,
            "vramUsedGb": 0.0,
            "vramTotalGb": 0.0,
            "freqMhz": 0,
            "powerW": 0.0,
        }

    def read(self, detailed):
        if not self._is_dgpu_awake():
            return self._empty()
        if not self._ensure_nvml():
            return self._empty()
        try:
            util = NvmlUtil()
            temp = ctypes.c_uint(0)
            mem = NvmlMem()
            clk = ctypes.c_uint(0)
            pwr = ctypes.c_uint(0)
            r1 = self.nvml.nvmlDeviceGetUtilizationRates(self.handle, ctypes.byref(util))
            r2 = self.nvml.nvmlDeviceGetTemperature(self.handle, 0, ctypes.byref(temp))
            r3 = self.nvml.nvmlDeviceGetMemoryInfo(self.handle, ctypes.byref(mem))
            r4 = self.nvml.nvmlDeviceGetClockInfo(self.handle, 0, ctypes.byref(clk)) if detailed else -1
            r5 = self.nvml.nvmlDeviceGetPowerUsage(self.handle, ctypes.byref(pwr)) if detailed else -1
            if r1 != 0 and r2 != 0 and r3 != 0:
                self.nvml_inited = False
                self.handle = None
                return self._empty()
            vram_pct = int(round((mem.used / mem.total) * 100)) if (r3 == 0 and mem.total > 0) else 0
            return {
                "available": True,
                "usage": int(util.gpu) if r1 == 0 else 0,
                "temp": int(temp.value) if r2 == 0 else 0,
                "vram": vram_pct,
                "vramUsedGb": round(mem.used / (1024 ** 3), 2) if r3 == 0 else 0.0,
                "vramTotalGb": round(mem.total / (1024 ** 3), 2) if r3 == 0 else 0.0,
                "freqMhz": int(clk.value) if r4 == 0 else 0,
                "powerW": round(pwr.value / 1000.0, 1) if r5 == 0 else 0.0,
            }
        except Exception:
            self.nvml_inited = False
            self.handle = None
            return self._empty()


def find_cpu_temp_path():
    preferred = ["k10temp", "coretemp", "zenpower", "cpu_thermal", "acpitz"]
    found = {}
    for hw in sorted(glob.glob("/sys/class/hwmon/hwmon*")):
        try:
            with open(os.path.join(hw, "name")) as f:
                name = f.read().strip().lower()
        except OSError:
            continue
        tpath = os.path.join(hw, "temp1_input")
        if os.path.isfile(tpath) and name not in found:
            found[name] = tpath
    for p in preferred:
        if p in found:
            return found[p]
    return None


def find_cpu_power_path():
    # Prefer direct hwmon power sensor (e.g. amdgpu APU package power on Ryzen laptops)
    for hw in sorted(glob.glob("/sys/class/hwmon/hwmon*")):
        try:
            with open(os.path.join(hw, "name")) as f:
                name = f.read().strip().lower()
        except OSError:
            continue
        if name in ("amdgpu", "zenpower", "k10temp", "coretemp"):
            for p in (os.path.join(hw, "power1_average"), os.path.join(hw, "power1_input")):
                if os.path.isfile(p) and os.access(p, os.R_OK):
                    return p
    return None


def find_fan_paths():
    cpu_fan = None
    gpu_fan = None
    for hw in sorted(glob.glob("/sys/class/hwmon/hwmon*")):
        for inp in sorted(glob.glob(os.path.join(hw, "fan*_input"))):
            lbl_path = inp.replace("_input", "_label")
            lbl = ""
            try:
                with open(lbl_path) as f:
                    lbl = f.read().strip().lower()
            except OSError:
                pass
            if "cpu" in lbl and not cpu_fan:
                cpu_fan = inp
            elif "gpu" in lbl and not gpu_fan:
                gpu_fan = inp
            elif not cpu_fan:
                cpu_fan = inp
            elif not gpu_fan:
                gpu_fan = inp
    return cpu_fan, gpu_fan


def read_int(path):
    if not path:
        return -1
    try:
        with open(path, "r") as f:
            return int(f.read().strip())
    except (OSError, ValueError):
        return -1


def read_cpu_times():
    with open("/proc/stat", "r") as f:
        parts = f.readline().split()
    vals = [int(x) for x in parts[1:]]
    idle = vals[3] + (vals[4] if len(vals) > 4 else 0)
    total = sum(vals)
    return idle, total


def read_cpu_freq_ghz(freq_paths):
    vals = []
    for p in freq_paths:
        v = read_int(p)
        if v > 0:
            vals.append(v)
    if not vals:
        return 0.0
    return round((sum(vals) / len(vals)) / 1_000_000.0, 2)


def read_mem_and_swap(detailed):
    info = {}
    keys = ("MemTotal", "MemAvailable", "SwapTotal", "SwapFree") if detailed else ("MemTotal", "MemAvailable")
    with open("/proc/meminfo", "r") as f:
        for line in f:
            if ":" in line:
                k, v = line.split(":", 1)
                if k in keys:
                    info[k] = int(v.strip().split()[0])
                    if len(info) == len(keys):
                        break
    mem_total = info.get("MemTotal", 0)
    mem_avail = info.get("MemAvailable", 0)
    mem_used = max(0, mem_total - mem_avail)
    mem_pct = int(round((mem_used / mem_total) * 100)) if mem_total > 0 else 0

    swap_total = info.get("SwapTotal", 0)
    swap_free = info.get("SwapFree", 0)
    swap_used = max(0, swap_total - swap_free)
    swap_pct = int(round((swap_used / swap_total) * 100)) if swap_total > 0 else 0

    kib_to_gib = 1024.0 * 1024.0
    return (
        mem_pct,
        round(mem_used / kib_to_gib, 1),
        round(mem_total / kib_to_gib, 1),
        swap_pct,
        round(swap_used / kib_to_gib, 1),
        round(swap_total / kib_to_gib, 1),
    )


def read_disk_root():
    try:
        du = shutil.disk_usage("/")
        pct = int(round((du.used / du.total) * 100)) if du.total > 0 else 0
        gib = 1024.0 ** 3
        return pct, round(du.used / gib, 1), round(du.total / gib, 1)
    except OSError:
        return 0, 0.0, 0.0


def main():
    set_pdeathsig()
    controlled = "--controlled" in sys.argv
    mode = os.read(0, 4096)[-1:] if controlled else b"p"
    if not mode:
        return
    cpu_temp_path = find_cpu_temp_path()
    cpu_fan_path, gpu_fan_path = find_fan_paths()
    freq_paths = None
    dgpu = DgpuReader()

    # Track max fan RPM (ASUS TUF nominal ~5800 RPM) for fan percentage
    max_fan_rpm = 5800

    prev_idle, prev_total = read_cpu_times()
    time.sleep(0.15)

    while mode:
        detailed = mode == b"p"
        idle, total = read_cpu_times()
        d_total = total - prev_total
        d_idle = idle - prev_idle
        prev_idle, prev_total = idle, total
        cpu_pct = int(round(((d_total - d_idle) / d_total) * 100)) if d_total > 0 else 0

        raw_temp = read_int(cpu_temp_path)
        cpu_temp = int(round(raw_temp / 1000.0)) if raw_temp > 0 else 0
        mem_pct, mem_used, mem_total, swap_pct, swap_used, swap_total = read_mem_and_swap(detailed)

        cpu_rpm = max(0, read_int(cpu_fan_path)) if cpu_fan_path else -1
        gpu_rpm = max(0, read_int(gpu_fan_path)) if gpu_fan_path else -1
        if cpu_rpm > max_fan_rpm:
            max_fan_rpm = cpu_rpm
        if gpu_rpm > max_fan_rpm:
            max_fan_rpm = gpu_rpm
        gpu = dgpu.read(detailed)
        data = {
            "cpuUsage": max(0, min(100, cpu_pct)),
            "cpuTemp": cpu_temp,
            "memUsage": max(0, min(100, mem_pct)),
            "cpuFan": cpu_rpm,
            "gpuFan": gpu_rpm if gpu["available"] else -1,
            "dgpuAvailable": gpu["available"],
            "gpuUsage": gpu["usage"],
            "gpuTemp": gpu["temp"],
            "gpuVram": gpu["vram"],
        }
        if detailed:
            if freq_paths is None:
                freq_paths = sorted(glob.glob("/sys/devices/system/cpu/cpu*/cpufreq/scaling_cur_freq"))
                cpu_power_path = find_cpu_power_path()
            raw_pwr = read_int(cpu_power_path)
            disk_pct, disk_used, disk_total = read_disk_root()
            data.update({
                "cpuFreqGhz": read_cpu_freq_ghz(freq_paths),
                "cpuPowerW": round(raw_pwr / 1_000_000.0, 1) if raw_pwr > 0 else 0.0,
                "memUsedGb": mem_used,
                "memTotalGb": mem_total,
                "swapUsage": max(0, min(100, swap_pct)),
                "swapUsedGb": swap_used,
                "swapTotalGb": swap_total,
                "diskUsage": max(0, min(100, disk_pct)),
                "diskUsedGb": disk_used,
                "diskTotalGb": disk_total,
                "cpuFanPct": round(max(0, cpu_rpm) * 100 / max_fan_rpm),
                "gpuFanPct": round(max(0, data["gpuFan"]) * 100 / max_fan_rpm),
                "gpuVramUsedGb": gpu["vramUsedGb"],
                "gpuVramTotalGb": gpu["vramTotalGb"],
                "gpuFreqMhz": gpu["freqMhz"],
                "gpuPowerW": gpu["powerW"],
            })
        print(json.dumps(data), flush=True)
        # Sleep until the next sample or a panel transition. EOF means the
        # owning shell was reloaded or closed, even if the PID stayed alive.
        interval = 2.0 if detailed else 4.0
        if not controlled:
            time.sleep(interval)
        elif select.select([0], [], [], interval)[0]:
            mode = os.read(0, 4096)[-1:]


if __name__ == "__main__":
    try:
        main()
    except (KeyboardInterrupt, BrokenPipeError):
        pass
