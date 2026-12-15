#!/usr/bin/env python3
"""Overall CPU utilization for the quickshell bar: prints "CPU 42%".

The bar calls this every second, so the /proc/stat delta is taken across
invocations using a small cache file in /tmp (no per-call sleep on the
steady state; the first call samples 0.25s to get a usable delta).
"""
import os
import sys
import time

CACHE = "/tmp/.bar-cpu"


def sample():
    """Busy/idle jiffies from the aggregate "cpu" line of /proc/stat."""
    with open("/proc/stat") as f:
        for line in f:
            if line.startswith("cpu "):
                return [int(x) for x in line.split()[1:8]]
                # user nice system idle iowait irq softirq
    return None


def usage_between(a, b):
    d = [x - y for x, y in zip(a, b)]
    total = sum(d)
    idle = d[3] + d[4]  # idle + iowait
    if total <= 0:
        return None
    return max(0.0, min(100.0, 100.0 * (total - idle) / total))


now = time.monotonic()
cur = sample()
if cur is None:
    print("CPU --")
    sys.exit(0)

try:
    with open(CACHE) as f:
        prev_t, raw = f.read().split("|")
        prev_t, prev = float(prev_t), [int(x) for x in raw.split(",")]
except (OSError, ValueError):
    prev_t, prev = None, None

with open(CACHE, "w") as f:
    f.write(f"{now}|{','.join(map(str, cur))}")

if prev is None:
    prev, prev_t = cur, now          # baseline for the short first sample
    time.sleep(0.25)
    cur, now = sample(), time.monotonic()

pct = usage_between(cur, prev) if prev else None
print("CPU --" if pct is None else f"CPU {pct:.0f}%")
