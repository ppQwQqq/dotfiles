#!/usr/bin/env python3
"""Frosted-glass system resource monitor for Super+R.

Overview page: CPU (total + per-core mini-bars), RAM/swap, GPU, disk
usage, network rates, temperature chips and the top processes — every
section header is a button that drills down into a detail page:

  CPU      per-core rows, load averages, context-switch/interrupt/fork
           rates, an adjustable sample interval (0.5–5 s) and the full
           process table with an "End task" (SIGTERM) button.
  MEMORY   the whole /proc/meminfo breakdown with bars + processes
           sorted by RSS.
  GPU      nvidia-smi everything: driver, fan, power draw/limit, clocks
           and the compute-app table (amdgpu sysfs fallback).
  DISKS    per-mount usage with sources + per-device I/O rates from
           /proc/diskstats.
  NETWORK  per-interface rate sparklines, totals, IP/SSID and the live
           connection list (ss).

- Launched with no args: shows the panel; if another instance is already
  running it is terminated instead, so the keybinding acts as a toggle.
  An optional argument (cpu/mem/gpu/disk/net) opens straight at a page.
- Esc goes back from a detail page to the overview, then closes.
"""
import ctypes
import os
import re
import subprocess
import sys
import time

from gtk4_panel import Adw, Gdk, Gio, GLib, Gtk, Pango, add_escape_handler, install_css, place_window, setup_prgname

setup_prgname("syspanel")

WIDTH = 600
FONT = '"FiraCode Nerd Font Propo", "Noto Sans CJK SC", sans-serif'
CLK_TCK = os.sysconf("SC_CLK_TCK")
PAGE = os.sysconf("SC_PAGE_SIZE")
NET_SKIP = ("lo", "docker", "veth", "br-", "virbr", "tap", "wg")
HWMON_GROUPS = {"coretemp": "CPU", "k10temp": "CPU", "zenpower": "CPU",
                "nvme": "NVMe", "jc42": "DIMM", "amdgpu": "GPU"}
DISK_RE = re.compile(
    r"^(nvme\d+n\d+(p\d+)?|sd[a-z]+\d*|vd[a-z]+\d*|mmcblk\d+(p\d+)?)$")
HIST = 90                    # sparkline samples (~seconds)

# /proc/meminfo rows for the MEMORY page; True → bar scaled to MemTotal.
MEM_ROWS = [
    ("MemAvailable", "available", True), ("MemFree", "free", True),
    ("Buffers", "buffers", True), ("Cached", "cached", True),
    ("SReclaimable", "slab reclaimable", True),
    ("AnonPages", "anon (app memory)", True),
    ("Mapped", "mapped files", True), ("Shmem", "shared / tmpfs", True),
    ("KernelStack", "kernel stacks", True),
    ("PageTables", "page tables", True),
    ("Dirty", "dirty writeback", True),
    ("Writeback", "writing back", False), ("SwapCached", "swap cache", False),
    ("SwapTotal", "swap total", False), ("SwapFree", "swap free", False),
    ("Committed_AS", "committed", False), ("VmallocUsed", "vmalloc", False),
]

CSS = f"""
* {{
    font-family: {FONT};
    font-size: 13px;
    outline-width: 0;
}}
window {{ background: transparent; }}
viewport, scrolledwindow {{ background: transparent; }}

.card {{
    background: rgba(22, 24, 33, 0.72);
    border: 1px solid rgba(255, 255, 255, 0.09);
    border-radius: 14px;
    color: #dfe2ee;
    transition: border-color 200ms ease, box-shadow 200ms ease;
}}

/* ---- header ---- */
.hdr {{ padding: 12px 10px 6px 16px; }}
.title {{ font-size: 15px; font-weight: 700; color: #c0caf5; }}
.gear {{
    background: transparent; border: none; border-radius: 8px;
    color: #9aa1b5; padding: 2px 6px; font-size: 15px;
}}
.gear:hover {{ background: rgba(255, 255, 255, 0.10); color: #dfe2ee; }}
separator {{ background: rgba(255, 255, 255, 0.07); min-height: 1px; }}

/* ---- sections & rows ---- */
.section {{
    color: #9aa1b5; font-size: 11px; font-weight: 700;
    padding: 10px 16px 4px;
}}
button.sectionbtn {{
    background: transparent; border: 1px solid transparent; border-radius: 8px;
    padding: 0 4px; margin: 0 -4px;
}}
button.sectionbtn:hover {{ background: rgba(255, 255, 255, 0.06); }}
button.sectionbtn:hover .section {{ color: #c0caf5; }}
button.sectionbtn.active {{
    background: rgba(122, 162, 247, 0.16);
    border-color: rgba(122, 162, 247, 0.62);
}}
button.sectionbtn.active .section {{ color: #c0caf5; }}
button.sectionbtn.active .sarrow {{ color: #7aa2f7; }}
.sarrow {{ color: #565f89; font-size: 14px; padding-right: 2px; }}
button.sectionbtn:hover .sarrow {{ color: #7aa2f7; }}
.row {{ padding: 3px 16px; }}
.rlabel {{ color: #dfe2ee; min-width: 58px; }}
.rvalue {{ color: #9aa1b5; font-size: 12px; }}
.rname {{ color: #c0caf5; font-weight: 600; }}
.corelbl {{ color: #565f89; font-size: 10.5px; min-width: 34px; }}
.corerow {{ padding: 1px 16px; }}

/* ---- bars ---- */
progressbar trough {{
    min-height: 6px; border-radius: 3px;
    background: rgba(255, 255, 255, 0.10);
}}
progressbar progress {{
    min-height: 6px; border-radius: 3px; background: #7aa2f7;
}}
progressbar.hot progress {{ background: #e0af68; }}
progressbar.crit progress {{ background: #f7768e; }}
progressbar.core trough {{
    min-width: 8px; min-height: 42px; border-radius: 3px;
    background: rgba(255, 255, 255, 0.10);
}}
progressbar.core progress {{
    min-width: 8px; min-height: 42px; border-radius: 3px; background: #7aa2f7;
}}
progressbar.core.hot progress {{ background: #e0af68; }}
progressbar.core.crit progress {{ background: #f7768e; }}
.cores {{ padding: 4px 16px 2px; }}

/* ---- misc ---- */
.chip {{
    font-size: 11.5px; color: #9aa1b5;
    background: rgba(255, 255, 255, 0.05);
    border-radius: 8px; padding: 3px 9px;
}}
.chip.hot {{ color: #e0af68; }}
.top-row {{ color: #b7bdd1; font-size: 12px; }}
.foot {{ color: #565f89; font-size: 11px; padding: 6px 16px 12px; }}
.status {{ color: #565f89; font-size: 11px; }}
.spinrow {{ padding: 6px 16px; }}
.spinlbl {{ color: #9aa1b5; font-size: 12px; }}

spinbutton {{
    background: rgba(255, 255, 255, 0.05);
    border: 1px solid rgba(255, 255, 255, 0.08);
    border-radius: 8px; padding: 0 2px;
}}
spinbutton entry {{
    background: transparent; border: none; box-shadow: none;
    min-width: 42px; color: #dfe2ee; padding: 2px 4px;
}}
spinbutton button {{
    background: transparent; border: none; color: #9aa1b5;
    padding: 0 6px; border-radius: 6px;
}}
spinbutton button:hover {{ background: rgba(255, 255, 255, 0.08); }}

.kbtn {{
    background: rgba(247, 118, 142, 0.12);
    border: 1px solid rgba(247, 118, 142, 0.35);
    border-radius: 9px; color: #f7768e; font-size: 12px; padding: 3px 12px;
}}
.kbtn:hover {{ background: rgba(247, 118, 142, 0.24); }}

/* ---- fan control ---- */
switch {{
    background: rgba(255, 255, 255, 0.08);
    border: 1px solid rgba(255, 255, 255, 0.08);
    border-radius: 12px;
}}
switch:checked {{ background: rgba(122, 162, 247, 0.45); }}
switch slider {{
    background: #c0caf5; border-radius: 10px; padding: 0;
    min-width: 18px; min-height: 18px; margin: 2px;
}}
switch:disabled {{ opacity: 0.45; }}
scale trough {{
    min-height: 6px; border-radius: 3px; background: rgba(255, 255, 255, 0.10);
}}
scale highlight {{
    min-height: 6px; border-radius: 3px; background: #7aa2f7;
}}
scale slider {{
    min-width: 13px; min-height: 22px; border-radius: 7px; padding: 0;
    background: #c0caf5; border: none; box-shadow: none; margin: -8px 0;
}}
scale slider:hover {{ background: #7aa2f7; }}
scale:disabled {{ opacity: 0.45; }}

.proc-header {{ color: #9aa1b5; font-weight: 700; font-size: 11px; }}
.proc-row {{ border-radius: 8px; }}
.proc-row:hover {{ background: rgba(255, 255, 255, 0.06); }}
.proc-row.selected {{ background: rgba(122, 162, 247, 0.25); color: #ffffff; }}
.proc-row.selected label {{ color: #ffffff; }}
.card.focused {{ border-color: rgba(122,162,247,.50); box-shadow: 0 0 12px 2px rgba(122,162,247,.18); }}
.card.light.focused {{ border-color: rgba(122,162,247,.50); box-shadow: 0 0 12px 2px rgba(122,162,247,.15); }}
.focus-indicator {{ font-size: 9px; color: #7aa2f7; padding: 0 4px; opacity: 0; transition: opacity 200ms ease; }}
.focused .focus-indicator {{ opacity: 1; }}
"""


def sh(*cmd):
    try:
        return subprocess.run(cmd, capture_output=True, text=True,
                              timeout=3).stdout.strip()
    except Exception:
        return ""


def read(path, default=""):
    try:
        with open(path) as f:
            return f.read().strip()
    except OSError:
        return default


def set_class(widget, name, on):
    if on:
        widget.add_css_class(name)
    else:
        widget.remove_css_class(name)


def human(b):
    for unit in ("B", "KiB", "MiB", "GiB", "TiB"):
        if abs(b) < 1024 or unit == "TiB":
            return f"{b:,.0f} {unit}" if unit == "B" else f"{b:.1f} {unit}"
        b /= 1024


def rate(b):
    return f"{human(b)}/s"


def place_centered():
    """Center the panel on the monitor the cursor is on (self-positioned,
    like the sibling panels — Lua move rules don't apply in 0.56)."""
    import json
    sig = os.environ.get("HYPRLAND_INSTANCE_SIGNATURE")
    if not sig:
        return

    def attempt(retries=10):
        try:
            def ask(*cmd):
                return json.loads(sh("hyprctl", "-i", sig, *cmd))
            mon = next((m for m in ask("monitors", "-j") if m.get("focused")),
                       None)
            me = next((c for c in ask("clients", "-j")
                       if c.get("pid") == os.getpid()), None)
            if mon and me:
                # monitors -j is physical pixels; window coords are logical.
                mscale = mon.get("scale") or 1
                x = mon["x"] + int((mon["width"] / mscale - w) // 2)
                y = mon["y"] + int((mon["height"] / mscale - h) // 2)
                lua = (f'hl.dsp.window.move({{ window = "address:'
                       f'{me["address"]}", x = {x}, y = {y} }})')
                sh("hyprctl", "-i", sig, "dispatch", lua)
            elif retries:
                GLib.timeout_add(150, attempt, retries - 1)
        except Exception:
            pass

    GLib.timeout_add(150, attempt, 10)


# ---- data helpers -----------------------------------------------------------

def cpu_jiffies():
    """/proc/stat per-cpu lines → [(busy, idle), ...]; v = user nice system
    idle iowait irq softirq steal …"""
    out = []
    for ln in read("/proc/stat").splitlines():
        f = ln.split()
        if not f or not f[0].startswith("cpu") or f[0] == "cpu":
            continue
        v = [int(x) for x in f[1:9]]
        v += [0] * (8 - len(v))          # user nice system idle iowait irq softirq steal
        busy = v[0] + v[1] + v[2] + v[5] + v[6] + v[7]
        idle = v[3] + v[4]
        out.append((busy, idle))
    return out


def cpu_freqs():
    """Per-core frequencies (MHz); /proc/cpuinfo fallback."""
    freqs = []
    base = "/sys/devices/system/cpu/cpu"
    for i in range(os.cpu_count() or 1):
        f = read(f"{base}{i}/cpufreq/scaling_cur_freq")
        if f:
            freqs.append(int(f) / 1000)
    if freqs:
        return freqs
    for ln in read("/proc/cpuinfo").splitlines():
        if ln.startswith("cpu MHz"):
            try:
                freqs.append(float(ln.split(":")[1]))
            except ValueError:
                pass
    return freqs


def cpu_mhz():
    freqs = cpu_freqs()
    return sum(freqs) / len(freqs) if freqs else 0.0


def meminfo():
    d = {}
    for ln in read("/proc/meminfo").splitlines():
        k, _, v = ln.partition(":")
        d[k.strip()] = float(v.split()[0]) * 1024
    return d


def net_dev():
    """{iface: (rx_bytes, tx_bytes)} for up, non-virtual interfaces."""
    out = {}
    for ln in read("/proc/net/dev").splitlines()[2:]:
        if ":" not in ln:
            continue
        name, _, rest = ln.partition(":")
        name = name.strip()
        if name.startswith(NET_SKIP):
            continue
        f = rest.split()
        state = read(f"/sys/class/net/{name}/operstate")
        if state and state != "up":
            continue
        out[name] = (int(f[0]), int(f[8]))
    return out


def disks():
    """[(mount, source, used, total, pcent), ...] for real filesystems."""
    out = []
    for ln in sh("df", "-B1", "-P", "-x", "tmpfs", "-x", "devtmpfs",
                 "-x", "efivarfs", "-x", "overlay", "-x", "squashfs"
                 ).splitlines()[1:]:
        f = ln.split()
        if len(f) < 6 or not f[5].startswith("/"):
            continue
        total = int(f[1])
        if total < 1024 ** 3:            # skip tiny mounts (< 1 GiB)
            continue
        out.append((f[5], f[0], int(f[2]), total, int(f[4].rstrip("%"))))
    return out[:5]


def disk_stats():
    """{dev: (bytes_read, bytes_written)} from /proc/diskstats sectors."""
    out = {}
    for ln in read("/proc/diskstats").splitlines():
        f = ln.split()
        if len(f) < 10 or not DISK_RE.match(f[2]):
            continue
        out[f[2]] = (int(f[5]) * 512, int(f[9]) * 512)
    return out


def gpu_state():
    """(name, util%, vram_used, vram_total, temp) or None — overview page."""
    d = gpu_detail()
    if not d:
        return None
    vu, vt = d["vram"]
    return (d["name"], d["load"] or 0.0, vu, vt, d["temp"] or 0.0)


def gpu_detail():
    """Full metric dict or None. NVIDIA via one nvidia-smi CSV query,
    amdgpu via sysfs; missing metrics are None."""
    def fl(s):
        try:
            return float(s)
        except (TypeError, ValueError):
            return None

    if os.access("/usr/bin/nvidia-smi", os.X_OK):
        ln = sh("nvidia-smi",
                "--query-gpu=name,driver_version,utilization.gpu,"
                "utilization.memory,memory.used,memory.total,"
                "temperature.gpu,fan.speed,power.draw,power.limit,"
                "clocks.current.graphics,clocks.current.memory",
                "--format=csv,noheader,nounits")
        f = [x.strip() for x in ln.split(",")]
        if len(f) != 12:
            return None
        apps = []
        for a in sh("nvidia-smi", "--query-compute-apps=pid,process_name,"
                    "used_memory", "--format=csv,noheader,nounits").splitlines():
            p = [x.strip() for x in a.split(",")]
            if len(p) == 3:
                apps.append(p)
        return {"name": f[0], "driver": f[1], "load": fl(f[2]),
                "memutil": fl(f[3]),
                "vram": ((fl(f[4]) or 0) * 2 ** 20, (fl(f[5]) or 0) * 2 ** 20),
                "temp": fl(f[6]), "fan": fl(f[7]),
                "power": (fl(f[8]), fl(f[9])),
                "gr": fl(f[10]), "memclk": fl(f[11]), "apps": apps}
    # amdgpu sysfs fallback
    for card in sorted(os.listdir("/sys/class/drm")):
        if not card.startswith("card") or "." in card:
            continue
        base = f"/sys/class/drm/{card}/device"
        busy = read(f"{base}/gpu_busy_percent")
        if busy:
            vu, vt = read(f"{base}/mem_info_vram_used"), \
                read(f"{base}/mem_info_vram_total")
            temp = None
            for h in ("hwmon/hwmon0/temp1_input", "hwmon/hwmon1/temp1_input"):
                t = read(f"{base}/{h}")
                if t:
                    temp = float(t) / 1000
                    break
            return {"name": "AMD GPU", "driver": "", "load": float(busy),
                    "memutil": None, "vram": (float(vu or 0), float(vt or 0)),
                    "temp": temp, "fan": None, "power": (None, None),
                    "gr": None, "memclk": None, "apps": []}
    return None


# ---- NVIDIA fan control (NVML in-process reads; writes need root) ----
# Fan policy/speed writes require a privileged caller, so the panel applies
# them via `pkexec /usr/local/bin/hypr-fanctl` (see hypr-fanctl.rules for the
# passwordless polkit rule). Reads work unprivileged.
NVML_FAN_AUTO, NVML_FAN_MANUAL = 0, 1
# NVML_STRUCT_VERSION(FanSpeedInfo, 1) = sizeof(v1_t)=12 | (1 << 24)
FAN_SPEED_INFO_V1 = 12 | (1 << 24)


class _FanSpeedInfo(ctypes.Structure):
    _fields_ = [("version", ctypes.c_uint),
                ("fan", ctypes.c_uint), ("rpm", ctypes.c_uint)]


_NVML = "uninit"


def nvml_open():
    """(lib, device, nfans) after one successful init, else None (memoized)."""
    global _NVML
    if _NVML not in ("uninit", "failed"):
        return _NVML
    if _NVML == "failed":
        return None
    try:
        lib = ctypes.CDLL("libnvidia-ml.so.1")
        lib.nvmlInit_v2()
        dev = ctypes.c_void_p()
        n = ctypes.c_uint()
        if lib.nvmlDeviceGetHandleByIndex_v2(0, ctypes.byref(dev)) or \
                lib.nvmlDeviceGetNumFans(dev, ctypes.byref(n)) or not n.value:
            _NVML = "failed"
            return None
        _NVML = (lib, dev, n.value)
    except Exception:
        _NVML = "failed"
    return _NVML if _NVML != "failed" else None


def fan_state():
    """{fans:[%], rpms:[rpm], policy, target, temp} via NVML, or None."""
    h = nvml_open()
    if not h:
        return None
    lib, dev, n = h
    fans, rpms = [], []
    try:
        for f in range(n):
            s = ctypes.c_uint()
            if lib.nvmlDeviceGetFanSpeed_v2(dev, f, ctypes.byref(s)):
                return None
            fans.append(s.value)
            info = _FanSpeedInfo(version=FAN_SPEED_INFO_V1, fan=f)
            if lib.nvmlDeviceGetFanSpeedRPM(dev, ctypes.byref(info)) == 0:
                rpms.append(info.rpm)
        pol, tgt, t = ctypes.c_uint(), ctypes.c_uint(), ctypes.c_uint()
        if lib.nvmlDeviceGetFanControlPolicy_v2(dev, 0, ctypes.byref(pol)) or \
                lib.nvmlDeviceGetTargetFanSpeed(dev, 0, ctypes.byref(tgt)) or \
                lib.nvmlDeviceGetTemperature(dev, 0, ctypes.byref(t)):
            return None
    except Exception:
        return None
    return {"fans": fans, "rpms": rpms, "policy": pol.value,
            "target": tgt.value, "temp": t.value}


def temps():
    """{group: °C} from hwmon (max per group), GPU merged in by caller."""
    groups = {}
    base = "/sys/class/hwmon"
    for h in sorted(os.listdir(base)) if os.path.isdir(base) else []:
        name = read(f"{base}/{h}/name")
        group = HWMON_GROUPS.get(name)
        if not group:
            continue
        for t in sorted(os.listdir(f"{base}/{h}")):
            if t.startswith("temp") and t.endswith("_input"):
                v = read(f"{base}/{h}/{t}")
                try:
                    c = float(v) / 1000
                except ValueError:
                    continue
                if c > 0 and c < 120:
                    groups[group] = max(groups.get(group, 0), c)
    return groups


def proc_snapshot():
    """{pid: (comm, utime+stime, rss_mb, state)} in one walk of /proc."""
    out = {}
    for entry in os.listdir("/proc"):
        if not entry.isdigit():
            continue
        stat = read(f"/proc/{entry}/stat")
        if not stat:
            continue
        try:
            rp = stat.rpartition(")")
            comm = rp[0].partition("(")[2]
            fields = rp[2].split()
            ticks = int(fields[11]) + int(fields[12])
            state = fields[0]
        except (IndexError, ValueError):
            continue
        rss = read(f"/proc/{entry}/statm").split()
        try:
            mb = int(rss[1]) * PAGE / 2 ** 20
        except (IndexError, ValueError):
            mb = 0.0
        out[int(entry)] = (comm, ticks, mb, state)
    return out


def net_static():
    """{iface: ip} plus SSID if any (queried once in a while, not polled)."""
    out = {}
    for ln in sh("ip", "-4", "-brief", "address").splitlines():
        f = ln.split()
        if len(f) >= 3 and "/" in f[2]:
            out[f[0]] = f[2].split("/")[0]
    ssid = ""
    for ln in sh("nmcli", "-t", "-f", "ACTIVE,SSID", "device", "wifi").splitlines():
        if ln.startswith("yes:"):
            ssid = ln[4:]
            break
    return out, ssid


def connections(limit=12):
    """([(proto, local, peer, proc)], more) from ss -tunp (ESTAB only)."""
    out = []
    for ln in sh("ss", "-tunp").splitlines()[1:]:
        f = ln.split()
        if len(f) < 6 or f[1] != "ESTAB":
            continue
        m = re.search(r'users:\(\("([^"]+)"', ln)
        out.append((f[0], f[4], f[5], m.group(1) if m else ""))
    return out[:limit], max(0, len(out) - limit)


# ---- GTK4 widgets -----------------------------------------------------------

class Sparkline(Gtk.DrawingArea):
    def __init__(self, hist):
        super().__init__()
        self.hist = hist
        self.set_content_width(400)
        self.set_content_height(54)
        self.set_draw_func(self._draw)

    def _draw(self, _area, cr, w, h):
        cr.set_source_rgba(1, 1, 1, 0.06); cr.set_line_width(1)
        cr.move_to(0, h / 2); cr.line_to(w, h / 2); cr.stroke()
        mx = max([2048.0] + [max(a, b) for a, b in self.hist])
        for idx, rgb in ((0, (0.478, 0.635, 0.969)), (1, (0.620, 0.807, 0.416))):
            cr.set_source_rgb(*rgb); cr.set_line_width(1.4)
            off = HIST - len(self.hist)
            for i, pair in enumerate(self.hist):
                x = (off + i) / (HIST - 1) * max(1, w)
                y = h - 3 - min(1.0, pair[idx] / mx) * (h - 6)
                (cr.line_to if i else cr.move_to)(x, y)
            cr.stroke()


class ProcRow:
    def __init__(self, table, pid):
        self.pid = pid; self.table = table
        self.row = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        self.row.add_css_class("row"); self.row.add_css_class("proc-row")
        self.cpu = Gtk.Label(xalign=1); self.cpu.set_width_chars(7)
        self.mem = Gtk.Label(xalign=1); self.mem.set_width_chars(8)
        self.pid_label = Gtk.Label(xalign=0); self.pid_label.set_width_chars(8)
        self.state = Gtk.Label(xalign=0); self.state.set_width_chars(3)
        self.command = Gtk.Label(xalign=0); self.command.set_hexpand(True)
        self.command.set_ellipsize(Pango.EllipsizeMode.END)
        for w in (self.cpu, self.mem, self.pid_label, self.state, self.command):
            self.row.append(w)
        click = Gtk.GestureClick(); click.connect("released", self._select); self.row.add_controller(click)

    def _select(self, *_):
        self.table.selected_pid = self.pid
        for item in self.table.rows.values(): item.row.remove_css_class("selected")
        self.row.add_css_class("selected")

    def update(self, pct, rss, state, comm):
        self.cpu.set_text(f"{pct:5.1f}%"); self.mem.set_text(f"{rss:6.0f}M")
        self.pid_label.set_text(str(self.pid)); self.state.set_text(state); self.command.set_text(comm)


class ProcTable(Gtk.Box):
    def __init__(self, mode):
        super().__init__(orientation=Gtk.Orientation.VERTICAL, spacing=4)
        self.mode = mode; self.rows = {}; self.selected_pid = None
        header = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8); header.add_css_class("row"); header.add_css_class("proc-header")
        for label, width, expand in (("CPU", 7, False), ("MEM", 8, False), ("PID", 8, False), ("S", 3, False), ("COMMAND", 0, True)):
            item = Gtk.Label(label=label, xalign=0); item.set_width_chars(width); item.set_hexpand(expand); header.append(item)
        self.append(header)
        bar = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8); bar.add_css_class("row")
        kill = Gtk.Button(label="End task"); kill.add_css_class("kbtn"); kill.connect("clicked", self._kill); bar.append(kill)
        self.status = Gtk.Label(xalign=0); self.status.add_css_class("status"); self.status.set_hexpand(True); bar.append(self.status)
        self.count = Gtk.Label(); self.count.add_css_class("chip"); bar.append(self.count); self.append(bar)
        self.list = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=0)
        scroll = Gtk.ScrolledWindow(); scroll.set_policy(Gtk.PolicyType.NEVER, Gtk.PolicyType.AUTOMATIC); scroll.set_min_content_height(240); scroll.set_child(self.list); self.append(scroll)

    def update(self, prev, now, span):
        values=[]
        for pid,(comm,tk,rss,state) in now.items():
            old=prev.get(pid); pct=(tk-old[1])/CLK_TCK/max(.2,span)*100 if old and old[0]==comm else 0.0
            values.append((pct,rss,pid,state,comm))
        values.sort(key=lambda x: x[0 if self.mode=='cpu' else 1], reverse=True)
        wanted={v[2] for v in values}
        for pid in list(self.rows):
            if pid not in wanted: self.list.remove(self.rows[pid].row); del self.rows[pid]
        for child in list_children(self.list): self.list.remove(child)
        for pct,rss,pid,state,comm in values:
            item=self.rows.setdefault(pid, ProcRow(self,pid)); item.update(pct,rss,state,comm); self.list.append(item.row)
            if pid == self.selected_pid: item.row.add_css_class("selected")
        self.count.set_text(f"{len(now)} processes")

    def _kill(self, *_):
        if not self.selected_pid: self.status.set_text("select a process first"); return
        try: os.kill(self.selected_pid, 15); self.status.set_text(f"sent SIGTERM to {self.selected_pid}")
        except ProcessLookupError: self.status.set_text(f"{self.selected_pid} is already gone")
        except PermissionError: self.status.set_text(f"no permission to signal {self.selected_pid}")


def list_children(widget):
    child=widget.get_first_child()
    while child:
        nxt=child.get_next_sibling(); yield child; child=nxt


class Panel(Adw.ApplicationWindow):
    def __init__(self, application, page=None):
        super().__init__(application=application, title="Resources")
        self.set_decorated(False); self.set_default_size(WIDTH, 660)
        self.n=0; self.cpu_interval=1.0; self.section_buttons={}
        self.prev_cpu=cpu_jiffies(); self.prev_net={}; self.prev_top={}; self.top_t0=time.monotonic()
        self.net_ips,self.ssid=net_static(); self.net_hist={}; self.net_rates={}; self.dk_prev={}
        self.cp_prev,self.cp_t0,self.cp_procs,self.cp_counters=[],time.monotonic(),{},{}
        self.mp_procs,self.mp_t0={},time.monotonic()
        self.gd_fan_drag=False; self.gd_fan_tid=None; self.gd_fan_sync=False
        self.gd_fan_want=None; self.gd_fan_want_t=0.0
        self.key_controller=Gtk.EventControllerKey(); self.key_controller.connect("key-pressed", self._on_key); self.add_controller(self.key_controller)
        card=Gtk.Box(orientation=Gtk.Orientation.VERTICAL); card.add_css_class("card")
        hdr=Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL,spacing=4); hdr.add_css_class("hdr")
        self.back=Gtk.Button(label="󰁍"); self.back.add_css_class("gear"); self.back.connect("clicked",lambda *_:self._show("overview")); hdr.append(self.back)
        title=Gtk.Label(label="󰾆  Resources",xalign=0); title.add_css_class("title"); title.set_hexpand(True); hdr.append(title)
        focus_dot=Gtk.Label(label="●"); focus_dot.add_css_class("focus-indicator"); focus_dot.set_tooltip_text("Window focused"); hdr.append(focus_dot)
        close=Gtk.Button(label="󰅖"); close.add_css_class("gear"); close.connect("clicked",lambda *_:self.close()); hdr.append(close)
        card.append(hdr); card.append(Gtk.Separator(orientation=Gtk.Orientation.HORIZONTAL))
        self.stack=Gtk.Stack(); self.stack.set_transition_type(Gtk.StackTransitionType.SLIDE_LEFT_RIGHT)
        for name,builder in (("overview",self._build_overview),("cpu",self._build_cpu_page),("mem",self._build_mem_page),("gpu",self._build_gpu_page),("disk",self._build_disk_page),("net",self._build_net_page)):
            scroll=Gtk.ScrolledWindow(); scroll.set_policy(Gtk.PolicyType.NEVER,Gtk.PolicyType.AUTOMATIC); scroll.set_min_content_height(620); body=Gtk.Box(orientation=Gtk.Orientation.VERTICAL); builder(body); scroll.set_child(body); self.stack.add_named(scroll,name)
        card.append(self.stack); self.set_content(card); self.back.set_visible(False)
        self.connect("notify::is-active", self._on_active_changed)
        self._on_active_changed(self, None)
        GLib.timeout_add(1000,self.tick); self.cpu_tid=GLib.timeout_add(1000,self._cpu_page_tick); self._show(page or "overview")

    def _on_active_changed(self, window, _pspec):
        set_class(self.get_content(), "focused", window.is_active())

    def _section(self,parent,title,page=None):
        if not page:
            lbl=Gtk.Label(label=title,xalign=0); lbl.add_css_class("section"); parent.append(lbl); return
        btn=Gtk.Button(); btn.add_css_class("sectionbtn"); btn.set_tooltip_text(f"Open {title.lower()} details")
        box=Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL,spacing=4); lbl=Gtk.Label(label=title,xalign=0); lbl.add_css_class("section"); lbl.set_hexpand(True); arrow=Gtk.Label(label="›"); arrow.add_css_class("sarrow"); box.append(lbl); box.append(arrow); btn.set_child(box); btn.connect("clicked",lambda *_ ,p=page:self._show(p)); parent.append(btn); self.section_buttons[page]=btn

    def _bar_row(self,parent,label):
        row=Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL,spacing=10); row.add_css_class("row"); lbl=Gtk.Label(label=label,xalign=0); lbl.add_css_class("rlabel"); bar=Gtk.ProgressBar(); bar.set_hexpand(True); val=Gtk.Label(xalign=1); val.add_css_class("rvalue"); val.set_width_chars(28); row.append(lbl); row.append(bar); row.append(val); parent.append(row); return bar,val
    def _kv_row(self,parent,label):
        row=Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL,spacing=10); row.add_css_class("row"); lbl=Gtk.Label(label=label,xalign=0); lbl.add_css_class("rlabel"); lbl.set_hexpand(True); val=Gtk.Label(xalign=1); val.add_css_class("rvalue"); row.append(lbl); row.append(val); parent.append(row); return val
    @staticmethod
    def _paint(bar,frac,hot=.70,crit=.90):
        frac=max(0,min(1,frac)); bar.set_fraction(frac); set_class(bar,"hot",hot<=frac<crit); set_class(bar,"crit",frac>=crit)

    def _build_overview(self,body):
        self._section(body,"CPU",page="cpu"); self.cpu_bar,self.cpu_val=self._bar_row(body,"total")
        cores=Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL,spacing=3,homogeneous=True); cores.add_css_class("cores"); self.core_bars=[]
        for i in range(os.cpu_count() or 1): b=Gtk.ProgressBar(orientation=Gtk.Orientation.VERTICAL); b.add_css_class("core"); b.set_size_request(8,42); cores.append(b); self.core_bars.append(b)
        body.append(cores); self._section(body,"MEMORY",page="mem"); self.ram_bar,self.ram_val=self._bar_row(body,"RAM"); self.swap_bar,self.swap_val=self._bar_row(body,"Swap")
        self.gpu_sec=Gtk.Box(orientation=Gtk.Orientation.VERTICAL); self._section(self.gpu_sec,"GPU",page="gpu"); self.gpu_name=Gtk.Label(xalign=0); self.gpu_name.add_css_class("rname"); self.gpu_name.add_css_class("row"); self.gpu_sec.append(self.gpu_name); self.gpu_bar,self.gpu_val=self._bar_row(self.gpu_sec,"load"); self.vram_bar,self.vram_val=self._bar_row(self.gpu_sec,"VRAM"); body.append(self.gpu_sec)
        self._section(body,"DISKS",page="disk"); self.disk_box=Gtk.Box(orientation=Gtk.Orientation.VERTICAL); body.append(self.disk_box); self.disk_rows={}
        self._section(body,"NETWORK",page="net"); self.net_box=Gtk.Box(orientation=Gtk.Orientation.VERTICAL); body.append(self.net_box); self.net_rows={}
        self._section(body,"TEMPERATURES"); self.temp_box=Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL,spacing=6); self.temp_box.add_css_class("row"); body.append(self.temp_box); self.temp_chips={}
        self._section(body,"TOP PROCESSES",page="cpu"); self.top_rows=[]
        for _ in range(5): lbl=Gtk.Label(xalign=0); lbl.add_css_class("top-row"); lbl.add_css_class("row"); body.append(lbl); self.top_rows.append(lbl)
        self.foot=Gtk.Label(xalign=0); self.foot.add_css_class("foot"); body.append(self.foot)

    def _build_cpu_page(self,body):
        self._section(body,"TOTAL"); self.cp_total,self.cp_total_val=self._bar_row(body,"all cores"); self._section(body,"SAMPLE INTERVAL")
        row=Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL,spacing=8); row.add_css_class("spinrow"); row.append(Gtk.Label(label="sample every")); spin=Gtk.SpinButton.new_with_range(.5,5,.5); spin.set_digits(1); spin.set_value(1); spin.connect("value-changed",self._set_interval); row.append(spin); row.append(Gtk.Label(label="s")); hint=Gtk.Label(label="applies to this page's sampling",xalign=1); hint.set_hexpand(True); row.append(hint); body.append(row)
        self._section(body,"LOAD AVERAGE"); self.cp_load=self._kv_row(body,"1 / 5 / 15 min"); self._section(body,"ACTIVITY"); self.cp_ctxt=self._kv_row(body,"context switches"); self.cp_intr=self._kv_row(body,"interrupts"); self.cp_fork=self._kv_row(body,"forks"); self._section(body,"CORES")
        grid=Gtk.Box(orientation=Gtk.Orientation.VERTICAL); self.cp_bars=[]; self.cp_pcts=[]
        for i in range(os.cpu_count() or 1): row=Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL,spacing=6); lbl=Gtk.Label(label=f"C{i:02d}"); lbl.add_css_class("corelbl"); bar=Gtk.ProgressBar(); bar.set_hexpand(True); pct=Gtk.Label(xalign=1); pct.set_width_chars(6); row.append(lbl); row.append(bar); row.append(pct); grid.append(row); self.cp_bars.append(bar); self.cp_pcts.append(pct)
        body.append(grid); self._section(body,"PROCESSES"); self.ptable_cpu=ProcTable("cpu"); body.append(self.ptable_cpu)
    def _build_mem_page(self,body):
        self._section(body,"MEMORY"); self.mp_used_bar,self.mp_used_val=self._bar_row(body,"used"); self.mp_avail_bar,self.mp_avail_val=self._bar_row(body,"available"); self.mp_swap_bar,self.mp_swap_val=self._bar_row(body,"swap"); self._section(body,"BREAKDOWN"); self.mp_bars={}; self.mp_kvs={}
        for key,label,isbar in MEM_ROWS: (self.mp_bars if isbar else self.mp_kvs)[key]=self._bar_row(body,label) if isbar else self._kv_row(body,label)
        self._section(body,"PROCESSES BY MEMORY"); self.ptable_mem=ProcTable("mem"); body.append(self.ptable_mem)
    def _build_gpu_page(self,body):
        self.gd_name=Gtk.Label(xalign=0); self.gd_name.add_css_class("rname"); self.gd_name.add_css_class("row"); body.append(self.gd_name); self._section(body,"SENSORS"); self.gd_driver=self._kv_row(body,"driver"); self.gd_temp=self._kv_row(body,"temperature"); self.gd_fan=self._kv_row(body,"fan")
        # FAN CONTROL: NVML policy readout + manual override (writes go
        # through pkexec -> /usr/local/bin/hypr-fanctl, see hypr-fanctl.rules).
        # Hidden entirely when NVML reports no controllable fans (amdgpu).
        self.gd_fansec=Gtk.Box(orientation=Gtk.Orientation.VERTICAL); self._section(self.gd_fansec,"FAN CONTROL")
        mrow=Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL,spacing=10); mrow.add_css_class("row"); mlbl=Gtk.Label(label="manual override",xalign=0); mlbl.add_css_class("rlabel"); mlbl.set_hexpand(True); self.gd_fansw=Gtk.Switch(); self.gd_fansw.set_valign(Gtk.Align.CENTER); self.gd_fansw.set_sensitive(False); self.gd_fansw.connect("state-set",self._fan_mode); mrow.append(mlbl); mrow.append(self.gd_fansw); self.gd_fansec.append(mrow)
        srow=Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL,spacing=10); srow.add_css_class("row"); slbl=Gtk.Label(label="speed",xalign=0); slbl.add_css_class("rlabel"); self.gd_fanadj=Gtk.Adjustment(value=0,lower=0,upper=100,step_increment=5,page_increment=10); self.gd_fanscale=Gtk.Scale(orientation=Gtk.Orientation.HORIZONTAL,adjustment=self.gd_fanadj); self.gd_fanscale.set_hexpand(True); self.gd_fanscale.set_draw_value(False); self.gd_fanscale.set_digits(0); self.gd_fanscale.set_sensitive(False); self.gd_fanscale.connect("value-changed",self._fan_slide)
        gesture=Gtk.GestureClick(); gesture.connect("pressed",lambda *_:setattr(self,"gd_fan_drag",True)); gesture.connect("released",lambda *_:setattr(self,"gd_fan_drag",False)); self.gd_fanscale.add_controller(gesture)
        self.gd_fanval=Gtk.Label(xalign=1); self.gd_fanval.add_css_class("rvalue"); self.gd_fanval.set_width_chars(14); srow.append(slbl); srow.append(self.gd_fanscale); srow.append(self.gd_fanval); self.gd_fansec.append(srow)
        self.gd_fanstat=Gtk.Label(xalign=0); self.gd_fanstat.add_css_class("status"); self.gd_fanstat.add_css_class("row"); self.gd_fansec.append(self.gd_fanstat)
        body.append(self.gd_fansec)
        self._section(body,"LOAD"); self.gd_bar,self.gd_val=self._bar_row(body,"compute"); self.gd_mbar,self.gd_mval=self._bar_row(body,"memory ctrl"); self.gd_vbar,self.gd_vval=self._bar_row(body,"VRAM"); self.gd_pbar,self.gd_pval=self._bar_row(body,"power"); self._section(body,"CLOCKS"); self.gd_gr=self._kv_row(body,"graphics"); self.gd_memclk=self._kv_row(body,"memory"); self._section(body,"COMPUTE PROCESSES"); self.gd_apps_box=Gtk.Box(orientation=Gtk.Orientation.VERTICAL); body.append(self.gd_apps_box); self.gd_none=Gtk.Label(label="no compute processes right now",xalign=0); self.gd_none.add_css_class("status"); body.append(self.gd_none)
    def _build_disk_page(self,body):
        self._section(body,"MOUNTS"); self.dkp_box=Gtk.Box(orientation=Gtk.Orientation.VERTICAL); body.append(self.dkp_box); self.dkp_rows={}
        self._section(body,"DEVICE I/O"); self.dkd_box=Gtk.Box(orientation=Gtk.Orientation.VERTICAL); body.append(self.dkd_box); self.dkd_rows={}
    def _build_net_page(self,body): self.np_box=Gtk.Box(orientation=Gtk.Orientation.VERTICAL,spacing=2); body.append(self.np_box); self.np_blocks={}; self._section(body,"CONNECTIONS"); self.np_conn=Gtk.Box(orientation=Gtk.Orientation.VERTICAL); body.append(self.np_conn)

    def _show(self,page):
        self.stack.set_visible_child_name(page)
        for name,button in self.section_buttons.items(): set_class(button,"active",name==page)
        self.back.set_visible(page!="overview")
        if page=="cpu": self._prime_cpu()
        elif page=="mem": self.mp_procs=proc_snapshot(); self.mp_t0=time.monotonic(); self._pg_mem()
        elif page=="gpu": self._pg_gpu()
        elif page=="disk": self.dk_prev={}; self._pg_disks()
        elif page=="net": self._pg_net(); self._pg_conn()
        else: self.tick()
    def _prime_cpu(self): self.cp_prev=cpu_jiffies(); self.cp_t0=time.monotonic(); self.cp_procs=proc_snapshot(); self.cp_counters={}
    def _set_interval(self,spin):
        self.cpu_interval=spin.get_value()
        if self.cpu_tid:
            GLib.source_remove(self.cpu_tid)
        self.cpu_tid=GLib.timeout_add(int(self.cpu_interval*1000),self._cpu_page_tick)
    def tick(self):
        self.n+=1; self._net_sample(); page=self.stack.get_visible_child_name()
        if page=="overview": self._ov_cpu(); self._ov_mem(); self._ov_net(); self._ov_top() if self.n%2==0 else None; self._ov_gpu() if self.n%3==0 else None; self._ov_temps() if self.n%3==0 else None; self._ov_disks() if self.n%3==0 else None; self.net_ips,self.ssid=net_static() if self.n%30==0 else (self.net_ips,self.ssid); self._foot()
        elif page=="mem": self._pg_mem()
        elif page=="gpu": self._pg_gpu()
        elif page=="disk": self._pg_disks()
        elif page=="net": self._pg_net(); self._pg_conn() if self.n%3==0 else None
        return True
    def _cpu_page_tick(self):
        if self.stack.get_visible_child_name()!="cpu": return True
        now=time.monotonic(); span=max(.2,now-self.cp_t0); self.cp_t0=now; cur=cpu_jiffies(); pcts=[]
        for (b0,i0),(b1,i1) in zip(self.cp_prev,cur): db,di=b1-b0,i1-i0; pcts.append(0 if db+di<=0 else max(0,1-di/(db+di)))
        self.cp_prev=cur
        if pcts:
            total=sum(pcts)/len(pcts); self._paint(self.cp_total,total); self.cp_total_val.set_text(f"{total*100:4.0f}%")
            for i,(bar,p) in enumerate(zip(self.cp_bars,pcts)): bar.set_fraction(p); set_class(bar,"hot",.7<=p<.9); set_class(bar,"crit",p>=.9); self.cp_pcts[i].set_text(f"{p*100:3.0f}%")
        snap=proc_snapshot(); self.ptable_cpu.update(self.cp_procs,snap,span); self.cp_procs=snap; return True
    def _ov_cpu(self):
        cur=cpu_jiffies(); pct=[]
        for (b0,i0),(b1,i1) in zip(self.prev_cpu,cur): db,di=b1-b0,i1-i0; pct.append(0 if db+di<=0 else max(0,1-di/(db+di)))
        self.prev_cpu=cur
        for bar,p in zip(self.core_bars,pct): bar.set_fraction(p); set_class(bar,"hot",.7<=p<.9); set_class(bar,"crit",p>=.9)
        total=sum(pct)/len(pct) if pct else 0; self._paint(self.cpu_bar,total); self.cpu_val.set_text(f"{total*100:4.0f}%  ·  {cpu_mhz()/1000:.2f} GHz avg")
    def _ov_mem(self):
        m=meminfo(); tot,avail=m.get("MemTotal",0),m.get("MemAvailable",0); used=tot-avail; self._paint(self.ram_bar,used/tot if tot else 0); self.ram_val.set_text(f"{human(used)} / {human(tot)}  ({used/tot*100:.0f}%)" if tot else "n/a"); st,sf=m.get("SwapTotal",0),m.get("SwapFree",0); self._paint(self.swap_bar,(st-sf)/st if st else 0); self.swap_val.set_text(f"{human(st-sf)} / {human(st)}" if st else "none")
    def _sync_rows(self,box,rows,keys,builder):
        if set(rows)!=set(keys):
            for child in list_children(box): box.remove(child)
            rows.clear()
            for key in keys: rows[key]=builder(key); box.append(rows[key][0] if isinstance(rows[key],tuple) else rows[key])
    def _ov_gpu(self):
        g=gpu_state(); self.gpu_sec.set_visible(g is not None)
        if not g:return
        name,u,vu,vt,temp=g; self.gpu_name.set_text(f"{name}  ·  {temp:.0f}°C" if temp else name); self._paint(self.gpu_bar,u/100); self.gpu_val.set_text(f"{u:.0f}%"); self._paint(self.vram_bar,vu/vt if vt else 0); self.vram_val.set_text(f"{human(vu)} / {human(vt)}" if vt else "n/a")
    def _ov_disks(self):
        cur={mnt:(src,u,t,p) for mnt,src,u,t,p in disks()}
        if set(cur) != set(self.disk_rows):
            for child in list_children(self.disk_box): self.disk_box.remove(child)
            self.disk_rows={}
            for mount in cur: self.disk_rows[mount]=self._bar_row(self.disk_box,mount)
        for mount,(src,used,total,pct_used) in cur.items():
            bar,val=self.disk_rows[mount]; self._paint(bar,pct_used/100)
            val.set_text(f"{human(used)} / {human(total)} ({pct_used}%) · {src}")
    def _net_sample(self):
        cur=net_dev(); now=time.monotonic(); rates={}
        for name,(rx,tx) in cur.items():
            if name in self.prev_net:
                prx,ptx,pt=self.prev_net[name]; dt=now-pt; rates[name]=((rx-prx)/dt,(tx-ptx)/dt,rx,tx) if dt>0 else (0,0,rx,tx)
            self.prev_net[name]=(rx,tx,now); hist=self.net_hist.setdefault(name,[]); hist.append(rates.get(name,(0,0))[:2]); del hist[:-HIST]
        self.net_rates=rates
    def _ov_net(self):
        cur=set(self.net_rates); self._sync_rows(self.net_box,self.net_rows,cur,lambda n:(Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL,spacing=8),Gtk.Label(xalign=1)))
        for n,(row,val) in self.net_rows.items():
            if not row.get_first_child(): row.add_css_class("row"); row.append(Gtk.Label(label=f"󰈀  {n}")); val.set_hexpand(True); row.append(val)
            r,t,rx,tx=self.net_rates.get(n,(0,0,0,0)); val.set_text(f"▼ {rate(r)}  ▲ {rate(t)}  Σ {human(rx)} / {human(tx)}")
    def _ov_temps(self):
        groups=temps(); g=gpu_state(); groups["GPU"]=max(groups.get("GPU",0),g[4]) if g and g[4] else groups.get("GPU",0); groups={k:v for k,v in groups.items() if v}
        if set(groups)!=set(self.temp_chips):
            for c in list_children(self.temp_box): self.temp_box.remove(c)
            self.temp_chips={}
            for n in groups: c=Gtk.Label(); c.add_css_class("chip"); self.temp_box.append(c); self.temp_chips[n]=c
        for n,v in groups.items(): self.temp_chips[n].set_text(f"{n}  {v:.0f}°C"); set_class(self.temp_chips[n],"hot",v>=60)
    def _ov_top(self):
        snap=proc_snapshot(); now=time.monotonic(); span=max(.5,now-self.top_t0); self.top_t0=now; vals=[]
        for pid,(comm,ticks,rss,_state) in snap.items():
            old=self.prev_top.get(pid)
            if old and old[0] == comm:
                pct=(ticks-old[1])/CLK_TCK/span*100
                if pct > .1: vals.append((pct,pid,comm,rss))
        vals.sort(reverse=True); self.prev_top=snap
        for index,label in enumerate(self.top_rows):
            if index < len(vals):
                pct,pid,comm,rss=vals[index]
                label.set_markup(f"<span foreground='#7aa2f7'>{pct:5.1f}%</span>  <span foreground='#565f89'>{rss:6.0f}M</span>  {GLib.markup_escape_text(comm)}")
            else: label.set_text("")
    def _foot(self):
        up=float(read("/proc/uptime").split()[0]); d,rem=divmod(int(up),86400); h,m=divmod(rem//60,60); self.foot.set_text(f"up {d}d {h:02d}:{m:02d}  ·  load {' '.join(read('/proc/loadavg').split()[:3])}")
    def _pg_mem(self):
        m=meminfo(); tot,avail=m.get("MemTotal",0),m.get("MemAvailable",0); used=tot-avail; self._paint(self.mp_used_bar,used/tot if tot else 0); self.mp_used_val.set_text(f"{human(used)} / {human(tot)}"); self._paint(self.mp_avail_bar,avail/tot if tot else 0); self.mp_avail_val.set_text(human(avail)); st,sf=m.get("SwapTotal",0),m.get("SwapFree",0); self._paint(self.mp_swap_bar,(st-sf)/st if st else 0); self.mp_swap_val.set_text(f"{human(st-sf)} / {human(st)}" if st else "none"); [ (self._paint(b,v/tot if tot else 0),val.set_text(human(v))) for k,(b,val) in self.mp_bars.items() for v in [m.get(k,0)]]; [val.set_text(human(m.get(k,0))) for k,val in self.mp_kvs.items()]; now=time.monotonic(); span=max(.5,now-self.mp_t0); self.mp_t0=now; snap=proc_snapshot(); self.ptable_mem.update(self.mp_procs,snap,span); self.mp_procs=snap
    def _fan_ctl(self,cmd):
        """Apply via pkexec; the polkit rule (hypr-fanctl.rules) makes this
        passwordless. Tracks what we asked for so ticks don't fight it."""
        try:
            subprocess.Popen(["pkexec","/usr/local/bin/hypr-fanctl",*cmd],
                             stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
        except OSError:
            self.gd_fanstat.set_text("pkexec failed to start")
            return
        self.gd_fan_want=(cmd[0]=="manual",int(cmd[1]) if cmd[0]=="manual" else None)
        self.gd_fan_want_t=time.monotonic()
        self.gd_fanstat.set_text(f"applying {'manual '+cmd[1]+'%' if cmd[0]=='manual' else 'driver curve'} …")
    def _fan_mode(self,_sw,state):
        if self.gd_fan_sync: return
        self.gd_fanscale.set_sensitive(state)
        if state: self._fan_ctl(["manual",str(int(self.gd_fanadj.get_value()))])
        else: self._fan_ctl(["auto"])
    def _fan_slide(self,adj):
        if self.gd_fan_sync or not self.gd_fansw.get_active(): return
        self.gd_fanval.set_text(f"{int(adj.get_value())}%")
        if self.gd_fan_tid: GLib.source_remove(self.gd_fan_tid)
        self.gd_fan_tid=GLib.timeout_add(400,self._fan_apply)
    def _fan_apply(self):
        self.gd_fan_tid=None
        if self.gd_fansw.get_active(): self._fan_ctl(["manual",str(int(self.gd_fanadj.get_value()))])
        return False
    def _pg_fans(self):
        fs=fan_state(); self.gd_fansec.set_visible(fs is not None)
        if not fs: return
        rpm=max(fs['rpms']) if fs['rpms'] else None
        self.gd_fan.set_text(" + ".join(f"{v}%" for v in fs['fans'])+(f"  ·  {rpm} rpm" if rpm else ""))
        manual=fs['policy']==NVML_FAN_MANUAL
        self.gd_fansw.set_sensitive(True)
        if self.gd_fan_want is not None:  # waiting for our own write to land
            want_manual,want_val=self.gd_fan_want
            if (fs['policy']==NVML_FAN_MANUAL)==want_manual and \
                    (want_val is None or want_val is not None and abs(fs['target']-want_val)<=4):
                self.gd_fan_want=None
            elif time.monotonic()-self.gd_fan_want_t>3.0:
                self.gd_fan_want=None
                self.gd_fanstat.set_text("could not apply — install the polkit rule, see ~/.config/hypr/hypr-fanctl.rules")
        if self.gd_fan_want is None:  # settled: reflect GPU truth
            if self.gd_fansw.get_active()!=manual:
                self.gd_fan_sync=True; self.gd_fansw.set_active(manual); self.gd_fansw.set_state(manual); self.gd_fan_sync=False
            self.gd_fanscale.set_sensitive(manual)
            self.gd_fansw.set_sensitive(True)
            if self.gd_fan_tid is None and not self.gd_fan_drag:
                shown=fs['target'] if manual else (max(fs['fans']) if fs['fans'] else 0)
                self.gd_fan_sync=True; self.gd_fanadj.set_value(shown); self.gd_fan_sync=False
                self.gd_fanval.set_text(f"{shown:.0f}%")
            self.gd_fanstat.set_text("manual — fans won't auto-ramp, switch off to restore" if manual else "driver temperature curve")
    def _pg_gpu(self):
        d=gpu_detail(); self.gd_name.set_text("no GPU detected" if not d else f"{d['name']}  ·  {d['driver']}" if d['driver'] else d['name']);
        if not d:return
        self.gd_driver.set_text(d['driver'] or 'n/a'); self.gd_temp.set_text(f"{d['temp']:.0f}°C" if d['temp'] is not None else 'n/a'); self.gd_fan.set_text(f"{d['fan']:.0f}%" if d['fan'] is not None else 'n/a'); self._paint(self.gd_bar,(d['load'] or 0)/100); self.gd_val.set_text(f"{d['load'] or 0:.0f}%"); self._paint(self.gd_mbar,(d['memutil'] or 0)/100); self.gd_mval.set_text(f"{d['memutil']:.0f}%" if d['memutil'] is not None else 'n/a'); vu,vt=d['vram']; self._paint(self.gd_vbar,vu/vt if vt else 0); self.gd_vval.set_text(f"{human(vu)} / {human(vt)}" if vt else 'n/a'); draw,limit=d['power']; self.gd_pval.set_text(f"{draw:.1f} / {limit:.0f} W" if draw is not None and limit else 'n/a'); self.gd_gr.set_text(f"{d['gr']:.0f} MHz" if d['gr'] is not None else 'n/a'); self.gd_memclk.set_text(f"{d['memclk']:.0f} MHz" if d['memclk'] is not None else 'n/a')
        for c in list_children(self.gd_apps_box): self.gd_apps_box.remove(c)
        for pid,name,mem in d['apps']:
            lbl=Gtk.Label(label=f"{pid}  {name}  {mem} MiB",xalign=0); lbl.add_css_class('row'); self.gd_apps_box.append(lbl)
        self.gd_none.set_visible(not d['apps'])
        self._pg_fans()
    def _pg_disks(self):
        mounts={mount:(source,used,total,pct) for mount,source,used,total,pct in disks()}
        if set(mounts) != set(self.dkp_rows):
            for child in list_children(self.dkp_box): self.dkp_box.remove(child)
            self.dkp_rows={}
            for mount in mounts: self.dkp_rows[mount]=self._bar_row(self.dkp_box,mount)
        for mount,(source,used,total,pct) in mounts.items():
            bar,value=self.dkp_rows[mount]; self._paint(bar,pct/100)
            value.set_text(f"{human(used)} / {human(total)} ({pct}%) · {source}")
        stats=disk_stats(); now=time.monotonic()
        if set(stats) != set(self.dkd_rows):
            for child in list_children(self.dkd_box): self.dkd_box.remove(child)
            self.dkd_rows={}
            for name in sorted(stats):
                row=Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL,spacing=8); row.add_css_class("row")
                label=Gtk.Label(label=name,xalign=0); label.add_css_class("rname")
                value=Gtk.Label(xalign=1); value.add_css_class("rvalue"); value.set_hexpand(True)
                row.append(label); row.append(value); self.dkd_box.append(row); self.dkd_rows[name]=value
        for name,(read_bytes,write_bytes) in stats.items():
            previous=self.dk_prev.get(name)
            if previous:
                stamp,old_read,old_write=previous; elapsed=now-stamp
                if elapsed > 0: self.dkd_rows[name].set_text(f"▼ {rate((read_bytes-old_read)/elapsed)}   ▲ {rate((write_bytes-old_write)/elapsed)}   Σ {human(read_bytes)} / {human(write_bytes)}")
            self.dk_prev[name]=(now,read_bytes,write_bytes)
    def _pg_net(self): self._ov_net()
    def _pg_conn(self):
        for c in list_children(self.np_conn): self.np_conn.remove(c)
        rows,more=connections()
        for proto,local,peer,proc in rows: l=Gtk.Label(label=f"{proto}  {local} → {peer}  {proc}",xalign=0); l.add_css_class('row'); self.np_conn.append(l)
        if not rows: l=Gtk.Label(label='no established connections',xalign=0); l.add_css_class('status'); self.np_conn.append(l)
    def _on_key(self,_c,keyval,_keycode,_state):
        if keyval==Gdk.KEY_Escape:
            if self.stack.get_visible_child_name()!='overview': self._show('overview')
            else:self.close()
            return True
        return False


def other_panels():
    me=os.getpid(); out=[]
    for entry in os.listdir('/proc'):
        if not entry.isdigit() or int(entry)==me: continue
        try: argv=open(f'/proc/{entry}/cmdline','rb').read().decode(errors='replace').split('\0')
        except OSError: continue
        if argv and 'python' in argv[0] and any(a.endswith('syspanel.py') for a in argv[1:]): out.append(int(entry))
    return out


def main():
    page=sys.argv[1] if len(sys.argv)>1 else None
    others=other_panels()
    if others:
        for pid in others:
            try: os.kill(pid,15)
            except OSError: pass
        return
    install_css(CSS); app=Adw.Application(application_id='org.hyprland.syspanel',flags=Gio.ApplicationFlags.NON_UNIQUE)
    def activate(application):
        panel=Panel(application,page); panel.present(); place_window(panel,WIDTH,660,mode='center')
    app.connect('activate',activate); app.run(None)

if __name__=='__main__': main()
