#!/usr/bin/env python3
"""Per-second network throughput for the quickshell bar:
prints "NET ↓1.2MB/s ↑45KB/s" (loopback excluded).

Like cpu-cores.py, the delta spans invocations via a /tmp cache file;
the first call samples 0.25s so the bar shows numbers immediately.
"""
import os
import sys
import time

CACHE = "/tmp/.bar-net"


def counters():
    """Total rx/tx bytes over all interfaces except loopback."""
    rx = tx = 0
    with open("/proc/net/dev") as f:
        for line in f.readlines()[2:]:  # skip the two header lines
            name, data = line.split(":")
            if name.strip() == "lo":
                continue
            fields = data.split()
            rx += int(fields[0])
            tx += int(fields[8])
    return rx, tx


def fmt(bps):
    for unit in ("B", "KB", "MB", "GB"):
        if bps < 1024 or unit == "GB":
            return f"{bps:.0f}{unit}/s" if bps < 10 else f"{bps:.1f}{unit}/s"
        bps /= 1024


now = time.monotonic()
cur = counters()

try:
    with open(CACHE) as f:
        prev_t, raw = f.read().split("|")
        prev_t = float(prev_t)
        prev = tuple(int(x) for x in raw.split(","))
except (OSError, ValueError):
    prev_t, prev = None, None

with open(CACHE, "w") as f:
    f.write(f"{now}|{cur[0]},{cur[1]}")

if prev is None:
    prev, prev_t = cur, now          # baseline for the short first sample
    time.sleep(0.25)
    cur, now = counters(), time.monotonic()

elapsed = now - prev_t if prev_t is not None else 0
if not prev or elapsed < 0.05:
    print("NET --")
    sys.exit(0)

rx = max(0, cur[0] - prev[0]) / elapsed
tx = max(0, cur[1] - prev[1]) / elapsed
print(f"NET ↓{fmt(rx)} ↑{fmt(tx)}")
