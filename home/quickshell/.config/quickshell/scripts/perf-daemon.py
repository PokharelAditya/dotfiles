#!/usr/bin/env python3
"""Low-resource telemetry daemon for Quickshell side performance bars.
Runs ONLY while performance bars are visible; zero subprocesses per tick.
MUX-aware: never wakes a suspended NVIDIA dGPU.
"""
import ctypes
import glob
import json
import os
import time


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
                status = f.read().strip().lower()
                return status == "active"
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

    def read(self):
        if not self._is_dgpu_awake():
            return {"available": False, "usage": 0, "temp": 0, "vram": 0}
        if not self._ensure_nvml():
            return {"available": False, "usage": 0, "temp": 0, "vram": 0}
        try:
            util = NvmlUtil()
            temp = ctypes.c_uint(0)
            mem = NvmlMem()
            r1 = self.nvml.nvmlDeviceGetUtilizationRates(self.handle, ctypes.byref(util))
            r2 = self.nvml.nvmlDeviceGetTemperature(self.handle, 0, ctypes.byref(temp))
            r3 = self.nvml.nvmlDeviceGetMemoryInfo(self.handle, ctypes.byref(mem))
            if r1 != 0 and r2 != 0 and r3 != 0:
                # Re-init next time if GPU reset/MUX changed
                self.nvml_inited = False
                self.handle = None
                return {"available": False, "usage": 0, "temp": 0, "vram": 0}
            vram_pct = int(round((mem.used / mem.total) * 100)) if (r3 == 0 and mem.total > 0) else 0
            return {
                "available": True,
                "usage": int(util.gpu) if r1 == 0 else 0,
                "temp": int(temp.value) if r2 == 0 else 0,
                "vram": vram_pct,
            }
        except Exception:
            self.nvml_inited = False
            self.handle = None
            return {"available": False, "usage": 0, "temp": 0, "vram": 0}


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


def read_mem_percent():
    total = avail = 0
    with open("/proc/meminfo", "r") as f:
        for line in f:
            if line.startswith("MemTotal:"):
                total = int(line.split()[1])
            elif line.startswith("MemAvailable:"):
                avail = int(line.split()[1])
            if total and avail:
                break
    if total <= 0:
        return 0
    return int(round(((total - avail) / total) * 100))


def main():
    cpu_temp_path = find_cpu_temp_path()
    cpu_fan_path, gpu_fan_path = find_fan_paths()
    dgpu = DgpuReader()

    prev_idle, prev_total = read_cpu_times()
    time.sleep(0.15)

    while True:
        idle, total = read_cpu_times()
        d_total = total - prev_total
        d_idle = idle - prev_idle
        prev_idle, prev_total = idle, total
        cpu_pct = int(round(((d_total - d_idle) / d_total) * 100)) if d_total > 0 else 0

        raw_temp = read_int(cpu_temp_path)
        cpu_temp = int(round(raw_temp / 1000.0)) if raw_temp > 0 else 0

        mem_pct = read_mem_percent()
        cpu_rpm = max(0, read_int(cpu_fan_path)) if cpu_fan_path else -1
        gpu_rpm = max(0, read_int(gpu_fan_path)) if gpu_fan_path else -1

        gpu = dgpu.read()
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
        print(json.dumps(data), flush=True)
        time.sleep(2.0)


if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        pass
