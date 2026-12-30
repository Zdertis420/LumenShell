#!/usr/bin/env python3
"""Compare ten matched observations against the locally exposed Linux sources."""

import json
import os
from pathlib import Path
import subprocess
import time


ROOT = Path(__file__).resolve().parents[2]
HELPER = ROOT / "scripts/bin/monitoring"


def call(operation, request):
    reply = json.loads(subprocess.check_output([HELPER, operation], input=json.dumps({"protocol": 1, **request}), text=True))
    assert reply["ok"], reply
    return reply["data"]


def sample(metric, source_id, group, previous=None):
    return call("sample", {"group": group, "requests": [{"metric": metric, "sourceId": source_id}],
                           "previous": previous, "budgetMs": 1000})


def counters():
    return list(map(int, Path("/proc/stat").read_text().splitlines()[0].split()[1:9]))


def memory():
    return {f[0].rstrip(":"): int(f[1])*1024 for line in Path("/proc/meminfo").read_text().splitlines()
            if len(f := line.split()) == 3 and f[2] == "kB"}


def sensor_reference(source_id):
    parts = source_id.split(":")
    if len(parts) != 4 or parts[1] == "thermal":
        return None
    physical = bytes.fromhex(parts[1]).decode()
    driver = bytes.fromhex(parts[2]).decode()
    channel = parts[3]
    for path in Path("/sys/class/hwmon").glob("hwmon*"):
        real = path.resolve()
        identity = (real / "device").resolve() if (real / "device").exists() else real.parent.parent
        if str(identity.relative_to("/sys")) == physical and (real / "name").read_text().strip() == driver:
            return real / (channel + "_input")
    return None


def compare(value, before, after, tolerance):
    assert min(before, after) - tolerance <= value <= max(before, after) + tolerance, (value, before, after, tolerance)


catalog = call("discover", {})
sources = catalog["sources"]
gpu = catalog["defaultGpuId"]
checks = []
for metric in ("cpu-temperature", "cpu-fan", "gpu-load", "gpu-temperature", "gpu-fan"):
    candidates = [s for s in sources if metric in s["metrics"]]
    if metric.startswith("gpu"):
        candidates = [s for s in candidates if s.get("deviceId") == gpu]
    else:
        candidates = [s for s in candidates if s["association"] == "cpu" or metric == "cpu-fan"]
    for source in sorted(candidates, key=lambda s: (s["rank"], s["id"])):
        if source["id"].startswith("sensor:"):
            path = sensor_reference(source["id"])
        elif metric == "gpu-load" and source["provider"] == "drm" and gpu.startswith("gpu:pci:"):
            path = Path("/sys/bus/pci/devices") / gpu.removeprefix("gpu:pci:") / "gpu_busy_percent"
        else:
            path = None
        if path and path.is_file():
            trial = sample(metric, source["id"], source["group"])["measurements"][0]
            if trial["state"] == "available":
                checks.append((metric, source, path))
                break

previous = sample("cpu-load", "system:cpu", "cpu")["previous"]
for index in range(10):
    time.sleep(2)
    before = counters()
    response = sample("cpu-load", "system:cpu", "cpu", previous)
    after = counters()
    current = response["measurements"][0]
    a = list(map(int, previous["counters"]))
    b = list(map(int, response["previous"]["counters"]))
    assert all(min(x, z) <= y <= max(x, z) for x, y, z in zip(before, b, after)), "CPU counter outside matched observations"
    delta = [y-x for x,y in zip(a,b)]
    expected = (sum(delta)-delta[3]-delta[4])/sum(delta)*100
    compare(current["value"], expected, expected, 5)
    previous = response["previous"]
    for metric, prefix, key in (("ram","Mem","MemAvailable"),("swap","Swap","SwapFree")):
        before = memory()
        result = sample(metric,"system:"+metric,"memory")["measurements"][0]
        after = memory()
        total = before[prefix+"Total"]
        if metric == "swap" and total == 0:
            assert result["state"] == "disabled"
        else:
            compare(result["value"], before[key], after[key], total*0.02)
    before = os.statvfs("/")
    disk = sample("disk","mount:/","disk:/")["measurements"][0]
    after = os.statvfs("/")
    compare(disk["value"],before.f_bavail*before.f_frsize,after.f_bavail*after.f_frsize,before.f_blocks*before.f_frsize*0.02)
    for metric, source, path in checks:
        factor = 1000 if metric.endswith("temperature") else 1
        before = float(path.read_text().strip())/factor
        result = sample(metric,source["id"],source["group"])["measurements"][0]
        after = float(path.read_text().strip())/factor
        tolerance = 1 if metric.endswith("temperature") else 50 if metric.endswith("fan") else 5
        compare(result["value"],before,after,tolerance)
    print(f"Matched observation {index+1}/10 passed",flush=True)

print("Verified ten intervals: cpu-load, ram, swap, disk, " + ", ".join(metric for metric, _, _ in checks))
for metric, source, _ in checks:
    print(f"{metric}: {source['label']} — {source['provider']}")
missing = set(("cpu-temperature","cpu-fan","gpu-load","gpu-temperature","gpu-fan")) - {metric for metric, _, _ in checks}
if missing:
    print("Physical source unavailable:", ", ".join(sorted(missing)))
